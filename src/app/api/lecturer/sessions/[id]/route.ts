import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import crypto from "crypto";

export async function GET(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  const { id } = await params;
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
    const { id } = await params;
    const body = await req.json();
    const { status, topic, custom_room } = body;

    const idx = dbStore.sessions.findIndex((s) => s.id === id);
    if (idx === -1) {
      return NextResponse.json({ error: "Sesi perkuliahan tidak ditemukan" }, { status: 404 });
    }

    if (status) dbStore.sessions[idx].status = status;
    if (topic) dbStore.sessions[idx].topic = topic;
    if (custom_room !== undefined) dbStore.sessions[idx].custom_room = custom_room;

    if (status === "OPEN") {
      dbStore.sessions[idx].ended_at = null;
      const newToken = "UG_TOKEN_" + Math.random().toString(36).substring(2, 9);
      dbStore.sessions[idx].active_qr_token = newToken;
      const expiresTimestamp = Date.now() + 15000;
      dbStore.sessions[idx].token_expires_at = new Date(expiresTimestamp).toISOString();
      dbStore.addValidToken(id, newToken, expiresTimestamp);
    } else if (status === "CLOSED") {
      dbStore.sessions[idx].ended_at = new Date().toISOString();
      dbStore.sessions[idx].active_qr_token = null;

      // Auto-mark absent enrolled students as ALPA when closing session
      const closedSession = dbStore.sessions[idx];
      const enrolled = dbStore.getEnrolledStudents(closedSession.class_id);
      const nowIso = new Date().toISOString();
      const alpaRecords: Array<{
        id: string;
        session_id: string;
        student_id: string;
        status: "ALPA";
        scanned_at: string;
      }> = [];

      for (const st of enrolled) {
        const hasAtt = dbStore.attendances.some(
          (a) => a.session_id === id && a.student_id === st.id
        );
        if (!hasAtt) {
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

    try {
      await supabaseAdmin
        .from("class_sessions")
        .update({
          ...(status && { status }),
          ...(topic && { topic }),
          ...(custom_room !== undefined && { custom_room }),
          ...(status === "OPEN" && {
            ended_at: null,
            active_qr_token: dbStore.sessions[idx].active_qr_token,
            token_expires_at: dbStore.sessions[idx].token_expires_at,
          }),
          ...(status === "CLOSED" && {
            ended_at: new Date().toISOString(),
            active_qr_token: null,
          }),
        })
        .eq("id", id);
    } catch (e) {
      console.warn("Supabase session update fallback:", e);
    }

    return NextResponse.json({
      message: "Sesi berhasil diperbarui",
      data: dbStore.getEnrichedSession(id),
    });
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal mengupdate sesi" }, { status: 500 });
  }
}

// Manual attendance correction by Lecturer
export async function PATCH(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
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

    const targetSession = dbStore.sessions.find((s) => s.id === sessionId);
    if (!targetSession) {
      return NextResponse.json({ error: "Sesi tidak ditemukan" }, { status: 404 });
    }

    const student = dbStore.students.find((s) => s.id === studentId);
    if (!student) {
      return NextResponse.json({ error: "Mahasiswa tidak ditemukan" }, { status: 404 });
    }

    const existingIdx = dbStore.attendances.findIndex(
      (a) => a.session_id === sessionId && a.student_id === studentId
    );

    if (existingIdx !== -1) {
      dbStore.attendances[existingIdx].status = status;
      try {
        await supabaseAdmin
          .from("attendances")
          .update({ status })
          .eq("session_id", sessionId)
          .eq("student_id", studentId);
      } catch (e) {
        console.warn("Supabase attendance update fallback:", e);
      }
    } else {
      const newAtt = {
        id: crypto.randomUUID(),
        session_id: sessionId,
        student_id: studentId,
        status,
        scanned_at: new Date().toISOString(),
        students: student,
      };
      dbStore.attendances.unshift(newAtt);
      try {
        await supabaseAdmin.from("attendances").insert({
          id: newAtt.id,
          session_id: sessionId,
          student_id: studentId,
          status,
          scanned_at: newAtt.scanned_at,
        });
      } catch (e) {
        console.warn("Supabase attendance insert fallback:", e);
      }
    }

    return NextResponse.json({
      message: `Status presensi untuk ${student.name} berhasil diperbarui menjadi ${status}`,
      attendances: dbStore.getAttendancesForSession(sessionId),
    });
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal mengubah status presensi" }, { status: 500 });
  }
}
