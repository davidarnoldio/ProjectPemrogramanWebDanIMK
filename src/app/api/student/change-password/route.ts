import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { getSession } from "@/lib/auth";
import { dbStore } from "@/lib/store";

export async function POST(req: Request) {
  try {
    const body = await req.json();
    const { nim, newPassword, currentPassword } = body;

    if (!nim || !newPassword || newPassword.length < 6) {
      return NextResponse.json(
        { error: "NIM dan kata sandi baru (minimal 6 karakter) wajib diisi." },
        { status: 400 }
      );
    }

    // 1. Session Verification
    const session = await getSession(req);
    if (!session) {
      return NextResponse.json(
        { error: "Sesi tidak valid. Silakan login terlebih dahulu." },
        { status: 401 }
      );
    }
    if (session.role === "STUDENT" && session.identifier !== nim) {
      return NextResponse.json(
        { error: "Akses ditolak: Anda hanya dapat mengubah kata sandi akun Anda sendiri." },
        { status: 403 }
      );
    }

    const student = dbStore.students.find((s) => s.nim === nim);
    if (!student) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan di sistem." },
        { status: 404 }
      );
    }

    // 2. Validate current password if provided
    if (currentPassword) {
      const actualCurrent = dbStore.getStudentPassword(nim);
      if (currentPassword !== actualCurrent) {
        return NextResponse.json(
          { error: "Kata sandi saat ini tidak sesuai." },
          { status: 401 }
        );
      }
    }

    // 3. Persist new password in memory store & disk
    dbStore.setStudentPassword(nim, newPassword);
    dbStore.persist();

    // 3. Try updating Supabase auth user password
    try {
      const email = `${nim}@student.ug.ac.id`;
      const { data: users } = await supabaseAdmin.auth.admin.listUsers();
      const targetUser = users?.users?.find((u) => u.email === email);

      if (targetUser) {
        await supabaseAdmin.auth.admin.updateUserById(targetUser.id, {
          password: newPassword,
        });

        await supabaseAdmin
          .from("profiles")
          .update({ must_change_password: false })
          .eq("id", targetUser.id);
      }
    } catch (e) {
      console.warn("Supabase auth change password fallback:", e);
    }

    return NextResponse.json({
      success: true,
      message: "Kata sandi berhasil diperbarui. Silakan gunakan kata sandi baru untuk login.",
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengubah kata sandi" },
      { status: 500 }
    );
  }
}
