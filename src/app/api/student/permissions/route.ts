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

  try {
    let query = supabaseAdmin
      .from("permissions")
      .select("*, students(*), class_sessions(*, classes(*, courses(*), lecturers(*)))")
      .order("created_at", { ascending: false });

    if (session.role === "STUDENT") {
      query = query.eq("student_id", session.id);
    }

    const { data, error } = await query;

    if (!error && data && data.length > 0) {
      return NextResponse.json(data);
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

    const targetSession = dbStore.getEnrichedSession(session_id);
    if (!targetSession) {
      return NextResponse.json(
        { error: "Sesi perkuliahan tidak ditemukan." },
        { status: 404 }
      );
    }

    const targetStudent = dbStore.students.find((s) => s.id === effectiveStudentId);
    if (!targetStudent) {
      return NextResponse.json(
        { error: "Data mahasiswa tidak ditemukan." },
        { status: 404 }
      );
    }

    const isEnrolled =
      dbStore.enrollments.some(
        (e) => e.class_id === targetSession.class_id && e.student_id === targetStudent.id
      ) ||
      targetSession.classes?.class_name.toLowerCase() === targetStudent.class_group.toLowerCase();

    if (!isEnrolled) {
      return NextResponse.json(
        { error: "Mahasiswa tidak terdaftar pada kelas sesi ini." },
        { status: 403 }
      );
    }

    const duplicate = dbStore.permissions.find(
      (p) =>
        p.session_id === session_id &&
        p.student_id === effectiveStudentId &&
        p.status !== "REJECTED"
    );
    if (duplicate) {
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

    // 1. Try Supabase insert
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

    // 2. Memory store
    dbStore.permissions.unshift(newPermission);

    return NextResponse.json(
      { message: "Surat izin/sakit berhasil diajukan dan menunggu persetujuan dosen", data: newPermission },
      { status: 201 }
    );
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal mengajukan izin" }, { status: 500 });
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

    const body = await req.json();
    const { permissionId, status } = body; // status: 'APPROVED' | 'REJECTED'

    if (!permissionId || !status) {
      return NextResponse.json({ error: "Permission ID dan status wajib diisi" }, { status: 400 });
    }

    const permIdx = dbStore.permissions.findIndex((p) => p.id === permissionId);
    if (permIdx === -1) {
      return NextResponse.json({ error: "Pengajuan tidak ditemukan" }, { status: 404 });
    }

    dbStore.permissions[permIdx].status = status;
    const perm = dbStore.permissions[permIdx];

    // Try Supabase update
    try {
      await supabaseAdmin
        .from("permissions")
        .update({ status })
        .eq("id", permissionId);
    } catch (sbErr) {
      console.warn("Supabase permission update fallback:", sbErr);
    }

    // If approved, also record in attendances with status IZIN or SAKIT
    if (status === "APPROVED") {
      const existingAtt = dbStore.attendances.find(
        (a) => a.session_id === perm.session_id && a.student_id === perm.student_id
      );

      const attendanceTime = new Date().toISOString();

      if (existingAtt) {
        existingAtt.status = perm.type;
        try {
          await supabaseAdmin
            .from("attendances")
            .update({ status: perm.type })
            .eq("id", existingAtt.id);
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

    return NextResponse.json({
      message: `Pengajuan izin telah di-${status.toLowerCase()}`,
      data: dbStore.permissions[permIdx],
    });
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal mengubah status izin" }, { status: 500 });
  }
}
