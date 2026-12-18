import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { supabaseAdmin } from "@/lib/supabase";
import { getSession } from "@/lib/auth";
import crypto from "crypto";

export async function GET(req: Request) {
  const session = await getSession(req);
  if (!session) {
    return NextResponse.json({ error: "Sesi tidak valid." }, { status: 401 });
  }

  dbStore.syncFromDisk();

  try {
    let query = supabaseAdmin
      .from("permissions")
      .select("*, students(*), class_sessions(*, classes(*, courses(*), lecturers(*)))")
      .order("created_at", { ascending: false });

    if (session.role === "STUDENT") {
      query = query.eq("student_id", session.id);
    }

    const { data, error } = await query;

    if (!error && Array.isArray(data)) {
      const mergedMap = new Map<string, any>();
      for (const row of data) mergedMap.set(row.id, row);

      let localList = dbStore.permissions;
      if (session.role === "STUDENT") {
        localList = localList.filter((p) => p.student_id === session.id);
      }
      for (const p of localList) {
        if (!mergedMap.has(p.id)) {
          const student = dbStore.students.find((s) => s.id === p.student_id);
          const sessionData = dbStore.getEnrichedSession(p.session_id);
          mergedMap.set(p.id, {
            ...p,
            students: student,
            class_sessions: sessionData,
          });
        }
      }
      return NextResponse.json(Array.from(mergedMap.values()));
    }
  } catch (sbErr) {
    console.warn("Supabase permissions query fallback:", sbErr);
  }

  let list = dbStore.permissions;
  if (session.role === "STUDENT") {
    list = list.filter((p) => p.student_id === session.id);
  }

  const permissions = list.map((p) => {
    const student = dbStore.students.find((s) => s.id === p.student_id);
    const sessionData = dbStore.getEnrichedSession(p.session_id);
    return {
      ...p,
      students: student,
      class_sessions: sessionData,
    };
  });

  return NextResponse.json(permissions);
}

export async function POST(req: Request) {
  try {
    const session = await getSession(req);
    if (!session) {
      return NextResponse.json({ error: "Sesi tidak valid." }, { status: 401 });
    }

    dbStore.syncFromDisk();
    const body = await req.json();
    const { session_id, student_id, type, reason, attachment_url } = body;
    const effectiveStudentId = session.role === "STUDENT" ? session.id : student_id;

    if (!session_id || !effectiveStudentId || !type || !reason) {
      return NextResponse.json(
        { error: "Sesi, Mahasiswa, Tipe (IZIN/SAKIT), dan Alasan wajib diisi" },
        { status: 400 }
      );
    }

    if (type !== "IZIN" && type !== "SAKIT") {
      return NextResponse.json(
        { error: "Tipe pengajuan harus IZIN atau SAKIT." },
        { status: 400 }
      );
    }

    // 1. Lookup session (Supabase-first, fallback dbStore)
    let targetSession: any = null;
    try {
      const { data: sbSession } = await supabaseAdmin
        .from("class_sessions")
        .select("*, classes(*, courses(*), lecturers(*))")
        .eq("id", session_id)
        .maybeSingle();
      if (sbSession) targetSession = sbSession;
    } catch (_) {}

    if (!targetSession) {
      targetSession = dbStore.getEnrichedSession(session_id);
    }

    if (!targetSession) {
      return NextResponse.json(
        { error: "Sesi perkuliahan tidak ditemukan." },
        { status: 404 }
      );
    }

    // 2. Lookup student (Supabase-first, fallback dbStore)
    let targetStudent: any = null;
    try {
      const { data: sbStudent } = await supabaseAdmin
        .from("students")
        .select("*")
        .eq("id", effectiveStudentId)
        .maybeSingle();
      if (sbStudent) targetStudent = sbStudent;
    } catch (_) {}

    if (!targetStudent) {
      targetStudent = dbStore.students.find((s) => s.id === effectiveStudentId);
    }

    if (!targetStudent) {
      return NextResponse.json(
        { error: "Data mahasiswa tidak ditemukan." },
        { status: 404 }
      );
    }

    // 3. Validate enrollment (Supabase-first + class_group match + dbStore)
    let isEnrolled =
      dbStore.enrollments.some(
        (e) => e.class_id === targetSession.class_id && e.student_id === targetStudent.id
      ) ||
      targetSession.classes?.class_name?.toLowerCase() ===
        targetStudent.class_group?.toLowerCase();

    if (!isEnrolled) {
      try {
        const { data: sbEnroll } = await supabaseAdmin
          .from("course_enrollments")
          .select("id")
          .eq("class_id", targetSession.class_id)
          .eq("student_id", targetStudent.id)
          .maybeSingle();
        if (sbEnroll) isEnrolled = true;
      } catch (_) {}
    }

    if (!isEnrolled) {
      return NextResponse.json(
        { error: "Mahasiswa tidak terdaftar pada kelas sesi ini." },
        { status: 403 }
      );
    }

    // 4. Duplicate check (Supabase-first + dbStore)
    let duplicateExists = Boolean(
      dbStore.permissions.find(
        (p) =>
          p.session_id === session_id &&
          p.student_id === effectiveStudentId &&
          p.status !== "REJECTED"
      )
    );
    if (!duplicateExists) {
      try {
        const { data: sbDup } = await supabaseAdmin
          .from("permissions")
          .select("id, status")
          .eq("session_id", session_id)
          .eq("student_id", effectiveStudentId)
          .neq("status", "REJECTED")
          .maybeSingle();
        if (sbDup) duplicateExists = true;
      } catch (_) {}
    }

    if (duplicateExists) {
      return NextResponse.json(
        { error: "Anda sudah mengajukan izin/sakit untuk sesi ini." },
        { status: 409 }
      );
    }

    const permissionId = crypto.randomUUID();
    const createdAt = new Date().toISOString();

    const newPermission = {
      id: permissionId,
      session_id,
      student_id: effectiveStudentId,
      type: type as "IZIN" | "SAKIT",
      reason,
      attachment_url: attachment_url || null,
      status: "PENDING" as const,
      created_at: createdAt,
    };

    // 5. Try Supabase insert
    try {
      await supabaseAdmin.from("permissions").insert({
        id: permissionId,
        session_id,
        student_id: effectiveStudentId,
        type,
        reason,
        attachment_url: attachment_url || null,
        status: "PENDING",
        created_at: createdAt,
      });
    } catch (sbErr) {
      console.warn("Supabase permission insert fallback:", sbErr);
    }

    // 6. Memory store
    dbStore.permissions.unshift(newPermission);
    dbStore.persist();

    return NextResponse.json(
      {
        message: "Surat izin/sakit berhasil diajukan dan menunggu persetujuan dosen",
        data: newPermission,
      },
      { status: 201 }
    );
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengajukan izin" },
      { status: 500 }
    );
  }
}

// Lecturer approval/rejection endpoint
export async function PATCH(req: Request) {
  try {
    const session = await getSession(req);
    if (!session || (session.role !== "LECTURER" && session.role !== "ADMIN")) {
      return NextResponse.json(
        { error: "Akses ditolak: Hanya Dosen atau Admin yang dapat memproses dispensasi." },
        { status: 403 }
      );
    }

    dbStore.syncFromDisk();
    const body = await req.json();
    const { permissionId, status } = body; // status: 'APPROVED' | 'REJECTED'

    if (!permissionId || !status) {
      return NextResponse.json(
        { error: "Permission ID dan status wajib diisi" },
        { status: 400 }
      );
    }

    if (status !== "APPROVED" && status !== "REJECTED") {
      return NextResponse.json(
        { error: "Status harus APPROVED atau REJECTED" },
        { status: 400 }
      );
    }

    // 1. Lookup permission (Supabase-first, fallback dbStore)
    let perm: any = null;
    try {
      const { data: sbPerm } = await supabaseAdmin
        .from("permissions")
        .select("*")
        .eq("id", permissionId)
        .maybeSingle();
      if (sbPerm) perm = sbPerm;
    } catch (_) {}

    const permIdx = dbStore.permissions.findIndex((p) => p.id === permissionId);
    if (!perm && permIdx !== -1) {
      perm = dbStore.permissions[permIdx];
    }

    if (!perm) {
      return NextResponse.json(
        { error: "Pengajuan tidak ditemukan" },
        { status: 404 }
      );
    }

    perm = { ...perm, status };

    if (permIdx !== -1) {
      dbStore.permissions[permIdx].status = status;
    }

    // 2. Supabase update
    try {
      const { data: sbUpdated } = await supabaseAdmin
        .from("permissions")
        .update({ status })
        .eq("id", permissionId)
        .select("*")
        .maybeSingle();
      if (sbUpdated) perm = sbUpdated;
    } catch (sbErr) {
      console.warn("Supabase permission update fallback:", sbErr);
    }

    // 3. If approved, also record in attendances with status IZIN or SAKIT
    if (status === "APPROVED") {
      const attendanceTime = new Date().toISOString();
      let existingAtt: any = null;

      try {
        const { data: sbAtt } = await supabaseAdmin
          .from("attendances")
          .select("*")
          .eq("session_id", perm.session_id)
          .eq("student_id", perm.student_id)
          .maybeSingle();
        if (sbAtt) existingAtt = sbAtt;
      } catch (_) {}

      const localAtt = dbStore.attendances.find(
        (a) => a.session_id === perm.session_id && a.student_id === perm.student_id
      );

      if (existingAtt || localAtt) {
        if (localAtt) localAtt.status = perm.type;
        try {
          await supabaseAdmin
            .from("attendances")
            .update({ status: perm.type })
            .eq("id", (existingAtt || localAtt).id);
        } catch (_) {}
      } else {
        const student = dbStore.students.find((s) => s.id === perm.student_id);
        const newAttId = crypto.randomUUID();
        dbStore.attendances.unshift({
          id: newAttId,
          session_id: perm.session_id,
          student_id: perm.student_id,
          status: perm.type,
          scanned_at: attendanceTime,
          students: student,
        });

        try {
          await supabaseAdmin.from("attendances").insert({
            id: newAttId,
            session_id: perm.session_id,
            student_id: perm.student_id,
            status: perm.type,
            scanned_at: attendanceTime,
          });
        } catch (_) {}
      }
    }

    dbStore.persist();

    return NextResponse.json({
      message: `Pengajuan izin telah di-${status.toLowerCase()}`,
      data: perm,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengubah status izin" },
      { status: 500 }
    );
  }
}
