import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import crypto from "crypto";

export async function GET(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  dbStore.syncFromDisk();
  const { id } = await params;

  // 1. Try Supabase-first query
  try {
    const { data: sbSession, error: sessErr } = await supabaseAdmin
      .from("class_sessions")
      .select("*, classes(*, courses(*), lecturers(*))")
      .eq("id", id)
      .maybeSingle();

    if (!sessErr && sbSession) {
      const [attRes, enrollRes, allStudentsRes] = await Promise.all([
        supabaseAdmin
          .from("attendances")
          .select("*, students(*)")
          .eq("session_id", id)
          .order("scanned_at", { ascending: false }),
        supabaseAdmin
          .from("course_enrollments")
          .select("student_id")
          .eq("class_id", sbSession.class_id),
        supabaseAdmin.from("students").select("*"),
      ]);

      const attendances = attRes.data || [];
      const enrolledIds = new Set(
        (enrollRes.data || []).map((e: any) => e.student_id)
      );
      const className = sbSession.classes?.class_name?.toLowerCase();
      const enrolledStudents = (allStudentsRes.data || []).filter(
        (s: any) =>
          enrolledIds.has(s.id) ||
          (className && s.class_group?.toLowerCase() === className)
      );

      return NextResponse.json({
        session: sbSession,
        attendances,
        enrolledStudents,
        stats: {
          totalEnrolled: enrolledStudents.length,
          totalPresent: attendances.filter((a: any) => a.status === "HADIR").length,
          totalPermission: attendances.filter((a: any) => a.status === "IZIN").length,
          totalSick: attendances.filter((a: any) => a.status === "SAKIT").length,
          totalAbsent: attendances.filter((a: any) => a.status === "ALPA").length,
        },
      });
    }
  } catch (e) {
    console.warn("Supabase GET /api/lecturer/sessions/[id] fallback:", e);
  }

  // 2. Fallback to local dbStore
  const session = dbStore.getEnrichedSession(id);
  if (!session) {
    return NextResponse.json({ error: "Sesi tidak ditemukan" }, { status: 404 });
  }

  const attendances = dbStore.getAttendancesForSession(id);
  const enrolledStudents = dbStore.getEnrolledStudents(session.class_id);

  return NextResponse.json({
    session,
    attendances,
    enrolledStudents,
    stats: {
      totalEnrolled: enrolledStudents.length,
      totalPresent: attendances.filter((a) => a.status === "HADIR").length,
      totalPermission: attendances.filter((a) => a.status === "IZIN").length,
      totalSick: attendances.filter((a) => a.status === "SAKIT").length,
      totalAbsent: attendances.filter((a) => a.status === "ALPA").length,
    },
  });
}

export async function PUT(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    dbStore.syncFromDisk();
    const { id } = await params;
    const body = await req.json();
    const { status, topic, custom_room } = body;

    // 1. Check session existence (Supabase-first, fallback dbStore)
    let sbSession: any = null;
    try {
      const { data } = await supabaseAdmin
        .from("class_sessions")
        .select("*, classes(*, courses(*), lecturers(*))")
        .eq("id", id)
        .maybeSingle();
      if (data) sbSession = data;
    } catch (_) {}

    const idx = dbStore.sessions.findIndex((s) => s.id === id);
    if (!sbSession && idx === -1) {
      return NextResponse.json({ error: "Sesi perkuliahan tidak ditemukan" }, { status: 404 });
    }

    const nowIso = new Date().toISOString();
    let newToken: string | null = null;
    let expiresIso: string | null = null;

    if (status === "OPEN") {
      newToken = "UG_TOKEN_" + Math.random().toString(36).substring(2, 9);
      const expiresTimestamp = Date.now() + 15000;
      expiresIso = new Date(expiresTimestamp).toISOString();
      dbStore.addValidToken(id, newToken, expiresTimestamp);
    }

    // 2. Update local store if present
    if (idx !== -1) {
      if (status) dbStore.sessions[idx].status = status;
      if (topic) dbStore.sessions[idx].topic = topic;
      if (custom_room !== undefined) dbStore.sessions[idx].custom_room = custom_room;

      if (status === "OPEN") {
        dbStore.sessions[idx].ended_at = null;
        dbStore.sessions[idx].active_qr_token = newToken;
        dbStore.sessions[idx].token_expires_at = expiresIso;
      } else if (status === "CLOSED") {
        dbStore.sessions[idx].ended_at = nowIso;
        dbStore.sessions[idx].active_qr_token = null;
      }
    }

    // 3. Update Supabase
    try {
      await supabaseAdmin
        .from("class_sessions")
        .update({
          ...(status && { status }),
          ...(topic && { topic }),
          ...(custom_room !== undefined && { custom_room }),
          ...(status === "OPEN" && {
            ended_at: null,
            active_qr_token: newToken,
            token_expires_at: expiresIso,
          }),
          ...(status === "CLOSED" && {
            ended_at: nowIso,
            active_qr_token: null,
          }),
        })
        .eq("id", id);
    } catch (e) {
      console.warn("Supabase session update fallback:", e);
    }

    // 4. Auto-mark absent enrolled students as ALPA when closing session
    if (status === "CLOSED") {
      const targetClassId = sbSession?.class_id || dbStore.sessions[idx]?.class_id;
      const targetClassName = sbSession?.classes?.class_name?.toLowerCase();

      let enrolled: any[] = [];
      let existingAttStudentIds = new Set<string>();

      try {
        const [enrollRes, allStudentsRes, attRes] = await Promise.all([
          supabaseAdmin.from("course_enrollments").select("student_id").eq("class_id", targetClassId),
          supabaseAdmin.from("students").select("*"),
          supabaseAdmin.from("attendances").select("student_id").eq("session_id", id),
        ]);
        if (allStudentsRes.data && allStudentsRes.data.length > 0) {
          const enrolledIds = new Set((enrollRes.data || []).map((e: any) => e.student_id));
          enrolled = allStudentsRes.data.filter(
            (s: any) =>
              enrolledIds.has(s.id) ||
              (targetClassName && s.class_group?.toLowerCase() === targetClassName)
          );
          existingAttStudentIds = new Set((attRes.data || []).map((a: any) => a.student_id));
        }
      } catch (_) {}

      if (enrolled.length === 0 && targetClassId) {
        enrolled = dbStore.getEnrolledStudents(targetClassId);
        existingAttStudentIds = new Set(
          dbStore.attendances.filter((a) => a.session_id === id).map((a) => a.student_id)
        );
      }

      const alpaRecords: Array<{
        id: string;
        session_id: string;
        student_id: string;
        status: "ALPA";
        scanned_at: string;
      }> = [];

      for (const st of enrolled) {
        if (!existingAttStudentIds.has(st.id)) {
          const alpaId = crypto.randomUUID();
          dbStore.attendances.push({
            id: alpaId,
            session_id: id,
            student_id: st.id,
            status: "ALPA",
            scanned_at: nowIso,
            students: st,
          });
          alpaRecords.push({
            id: alpaId,
            session_id: id,
            student_id: st.id,
            status: "ALPA",
            scanned_at: nowIso,
          });
        }
      }

      if (alpaRecords.length > 0) {
        try {
          await supabaseAdmin.from("attendances").insert(alpaRecords);
        } catch (e) {
          console.warn("Supabase auto-ALPA insert fallback:", e);
        }
      }
    }

    dbStore.persist();

    const updatedData =
      dbStore.getEnrichedSession(id) ||
      (sbSession
        ? {
            ...sbSession,
            ...(status && { status }),
            ...(topic && { topic }),
            ...(custom_room !== undefined && { custom_room }),
          }
        : null);

    return NextResponse.json({
      message: "Sesi berhasil diperbarui",
      data: updatedData,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengupdate sesi" },
      { status: 500 }
    );
  }
}

// Manual attendance correction by Lecturer
export async function PATCH(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    dbStore.syncFromDisk();
    const { id: sessionId } = await params;
    const body = await req.json();
    const { studentId, status } = body; // status: 'HADIR' | 'IZIN' | 'SAKIT' | 'ALPA'

    if (!studentId || !status) {
      return NextResponse.json(
        { error: "Student ID dan Status presensi wajib dikirim" },
        { status: 400 }
      );
    }

    const allowedStatuses = ["HADIR", "IZIN", "SAKIT", "ALPA"];
    if (!allowedStatuses.includes(status)) {
      return NextResponse.json(
        { error: "Status presensi tidak valid. Gunakan HADIR, IZIN, SAKIT, atau ALPA." },
        { status: 400 }
      );
    }

    // Verify session exists (Supabase-first, fallback dbStore)
    let sessionExists = dbStore.sessions.some((s) => s.id === sessionId);
    if (!sessionExists) {
      try {
        const { data } = await supabaseAdmin
          .from("class_sessions")
          .select("id")
          .eq("id", sessionId)
          .maybeSingle();
        if (data) sessionExists = true;
      } catch (_) {}
    }
    if (!sessionExists) {
      return NextResponse.json({ error: "Sesi tidak ditemukan" }, { status: 404 });
    }

    // Verify student exists (Supabase-first, fallback dbStore)
    let student: any = dbStore.students.find((s) => s.id === studentId);
    if (!student) {
      try {
        const { data } = await supabaseAdmin
          .from("students")
          .select("*")
          .eq("id", studentId)
          .maybeSingle();
        if (data) student = data;
      } catch (_) {}
    }
    if (!student) {
      return NextResponse.json({ error: "Mahasiswa tidak ditemukan" }, { status: 404 });
    }

    const scannedAt = new Date().toISOString();

    // Update or insert in Supabase
    try {
      const { data: sbExisting } = await supabaseAdmin
        .from("attendances")
        .select("id")
        .eq("session_id", sessionId)
        .eq("student_id", studentId)
        .maybeSingle();

      if (sbExisting) {
        await supabaseAdmin
          .from("attendances")
          .update({ status })
          .eq("id", sbExisting.id);
      } else {
        await supabaseAdmin.from("attendances").insert({
          id: crypto.randomUUID(),
          session_id: sessionId,
          student_id: studentId,
          status,
          scanned_at: scannedAt,
        });
      }
    } catch (e) {
      console.warn("Supabase attendance patch fallback:", e);
    }

    // Update or insert in local dbStore
    const existingIdx = dbStore.attendances.findIndex(
      (a) => a.session_id === sessionId && a.student_id === studentId
    );
    if (existingIdx !== -1) {
      dbStore.attendances[existingIdx].status = status;
    } else {
      dbStore.attendances.unshift({
        id: crypto.randomUUID(),
        session_id: sessionId,
        student_id: studentId,
        status,
        scanned_at: scannedAt,
        students: student,
      });
    }
    dbStore.persist();

    // Return latest attendances (Supabase-first, fallback dbStore)
    let latestAttendances: any[] = dbStore.getAttendancesForSession(sessionId);
    try {
      const { data: sbAtts } = await supabaseAdmin
        .from("attendances")
        .select("*, students(*)")
        .eq("session_id", sessionId)
        .order("scanned_at", { ascending: false });
      if (sbAtts && sbAtts.length > 0) latestAttendances = sbAtts;
    } catch (_) {}

    return NextResponse.json({
      message: `Status presensi untuk ${student.name} berhasil diperbarui menjadi ${status}`,
      attendances: latestAttendances,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengubah status presensi" },
      { status: 500 }
    );
  }
}
