import { NextResponse } from "next/server";
import { supabase, supabaseAdmin } from "@/lib/supabase";
import { getSession } from "@/lib/auth";
import { dbStore } from "@/lib/store";

export async function POST(req: Request) {
  try {
    dbStore.syncFromDisk();
    const body = await req.json();
    const { nim, newPassword, currentPassword } = body;
    const cleanNim = String(nim || "").trim();

    if (!cleanNim || !newPassword || newPassword.length < 6) {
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
    if (
      session.role === "STUDENT" &&
      String(session.identifier || "").toLowerCase() !== cleanNim.toLowerCase()
    ) {
      return NextResponse.json(
        { error: "Akses ditolak: Anda hanya dapat mengubah kata sandi akun Anda sendiri." },
        { status: 403 }
      );
    }

    // 2. Lookup student (Supabase-first, fallback dbStore)
    let student: any = null;
    try {
      const { data: sbStudent } = await supabaseAdmin
        .from("students")
        .select("*")
        .ilike("nim", cleanNim)
        .maybeSingle();
      if (sbStudent) student = sbStudent;
    } catch (_) {}

    if (!student) {
      student = dbStore.students.find(
        (s) => s.nim.toLowerCase() === cleanNim.toLowerCase()
      );
    }

    if (!student) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan di sistem." },
        { status: 404 }
      );
    }

    const email = `${student.nim}@student.ug.ac.id`;
    let verifiedAuthUserId: string | null = student.profile_id || null;

    // 3. Validate current password if provided (Supabase Auth first, fallback dbStore / default NIM)
    if (currentPassword) {
      let currentValid = false;

      try {
        const { data: signInData, error: signInErr } =
          await supabase.auth.signInWithPassword({
            email,
            password: currentPassword,
          });
        if (!signInErr && signInData?.user) {
          currentValid = true;
          verifiedAuthUserId = signInData.user.id;
        }
      } catch (_) {}

      if (!currentValid) {
        const actualCurrent = dbStore.getStudentPassword(student.nim);
        if (currentPassword === actualCurrent) {
          currentValid = true;
        }
      }

      if (!currentValid) {
        return NextResponse.json(
          { error: "Kata sandi saat ini tidak sesuai." },
          { status: 401 }
        );
      }
    }

    // 4. Persist new password in memory store & disk
    dbStore.setStudentPassword(student.nim, newPassword);
    dbStore.persist();

    // 5. Update Supabase Auth user directly by ID (or create if missing — avoids listUsers 50-user cap)
    try {
      let updatedAuthId: string | null = null;

      if (verifiedAuthUserId) {
        const { data: updatedUser, error: updateErr } =
          await supabaseAdmin.auth.admin.updateUserById(verifiedAuthUserId, {
            password: newPassword,
          });
        if (!updateErr && updatedUser?.user) {
          updatedAuthId = updatedUser.user.id;
        }
      }

      if (!updatedAuthId) {
        // Fallback: try creating Auth user if it did not exist yet, or paginate listUsers
        const { data: createdAuth, error: createErr } =
          await supabaseAdmin.auth.admin.createUser({
            email,
            password: newPassword,
            email_confirm: true,
            user_metadata: {
              name: student.name,
              role: "STUDENT",
              nim: student.nim,
              class_group: student.class_group,
            },
          });

        if (!createErr && createdAuth?.user) {
          updatedAuthId = createdAuth.user.id;
          await supabaseAdmin
            .from("students")
            .update({ profile_id: updatedAuthId })
            .eq("id", student.id);
        } else {
          // User exists with a different ID than student.profile_id: paginate through listUsers
          let page = 1;
          const perPage = 200;
          while (!updatedAuthId && page <= 25) {
            const { data: pageData } = await supabaseAdmin.auth.admin.listUsers({
              page,
              perPage,
            });
            const list = pageData?.users || [];
            const match = list.find(
              (u) => u.email?.toLowerCase() === email.toLowerCase()
            );
            if (match) {
              await supabaseAdmin.auth.admin.updateUserById(match.id, {
                password: newPassword,
              });
              updatedAuthId = match.id;
              break;
            }
            if (list.length < perPage) break;
            page++;
          }
        }
      }

      if (updatedAuthId) {
        await supabaseAdmin.from("profiles").upsert({
          id: updatedAuthId,
          name: student.name,
          role: "STUDENT",
          must_change_password: false,
        });
      }
    } catch (e) {
      console.warn("Supabase auth change password fallback:", e);
    }

    return NextResponse.json({
      success: true,
      message:
        "Kata sandi berhasil diperbarui. Silakan gunakan kata sandi baru untuk login.",
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengubah kata sandi" },
      { status: 500 }
    );
  }
}
