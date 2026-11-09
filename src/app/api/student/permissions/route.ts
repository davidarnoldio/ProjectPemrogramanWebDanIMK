import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { supabaseAdmin } from "@/lib/supabase";
import crypto from "crypto";

export async function GET() {
  try {
    const { data, error } = await supabaseAdmin
      .from("permissions")
      .select("*, students(*), class_sessions(*, classes(*, courses(*), lecturers(*)))")
      .order("created_at", { ascending: false });

    if (!error && data && data.length > 0) {
      return NextResponse.json(data);
    }
  } catch (sbErr) {
    console.warn("Supabase permissions query fallback:", sbErr);
  }

  const permissions = dbStore.permissions.map((p) => {
    const student = dbStore.students.find((s) => s.id === p.student_id);
    const session = dbStore.getEnrichedSession(p.session_id);
    return {
      ...p,
      students: student,
      class_sessions: session,
    };
  });

  return NextResponse.json(permissions);
}

export async function POST(req: Request) {
  try {
    const body = await req.json();
    const { session_id, student_id, type, reason, attachment_url } = body;

    if (!session_id || !student_id || !type || !reason) {
      return NextResponse.json(
        { error: "Sesi, Mahasiswa, Tipe (IZIN/SAKIT), dan Alasan wajib diisi" },
        { status: 400 }
      );
    }

    const permissionId = crypto.randomUUID();
    const createdAt = new Date().toISOString();

    const newPermission = {
      id: permissionId,
      session_id,
      student_id,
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
        student_id,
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
