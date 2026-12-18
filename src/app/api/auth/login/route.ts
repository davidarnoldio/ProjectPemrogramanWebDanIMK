import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { supabase, supabaseAdmin } from "@/lib/supabase";
import { signSessionToken, setSessionCookie } from "@/lib/auth";

export async function POST(req: Request) {
  try {
    dbStore.syncFromDisk();
    const body = await req.json();
    const { email, identifier, nim, password, role } = body;

    // Normalizing inputs
    const inputIdentifier = (identifier || email || nim || "").toString().trim().toLowerCase();
    const inputPassword = (password || "").toString().trim();

    if (!inputIdentifier || !inputPassword) {
      return NextResponse.json(
        { error: "Identitas (Email/NIDN/NIM) dan Kata Sandi wajib diisi." },
        { status: 400 }
      );
    }

    // 1. ADMIN AUTHENTICATION
    if (role === "ADMIN" || inputIdentifier.includes("@adminkampus.com")) {
      const allowedAdminEmails = [
        "admin@adminkampus.com",
        "baak@adminkampus.com",
        "superadmin@adminkampus.com",
      ];
      const isAdminEmail =
        inputIdentifier.endsWith("@adminkampus.com") ||
        allowedAdminEmails.includes(inputIdentifier);

      if (!isAdminEmail) {
        return NextResponse.json(
          { error: "Email admin harus berakhiran @adminkampus.com" },
          { status: 401 }
        );
      }

      // Admin valid password check (env override or default admin123)
      const expectedAdminPassword = process.env.ADMIN_PASSWORD || "admin123";
      const isValidPassword = inputPassword === expectedAdminPassword;

      if (!isValidPassword) {
        return NextResponse.json(
          { error: "Kata sandi akun Admin tidak valid." },
          { status: 401 }
        );
      }

      const user = {
        id: "00000000-0000-0000-0000-000000000001",
        email: inputIdentifier,
        name: "Administrator BAAK Gunadarma",
        role: "ADMIN" as const,
      };

      const token = await signSessionToken(user, 24);
      const res = NextResponse.json({
        success: true,
        message: "Login Admin berhasil.",
        user,
        token,
      });
      setSessionCookie(res, token, 24);
      return res;
    }

    // 2. LECTURER AUTHENTICATION (Supabase-first with local dbStore fallback)
    if (
      role === "LECTURER" ||
      inputIdentifier.includes("@dosenkampus.com") ||
      inputIdentifier.includes("@gunadarma.ac.id") ||
      inputIdentifier.includes("@lecturer.ug.ac.id")
    ) {
      let lecturer = null;

      // 2a. Try Supabase first
      try {
        const { data: sbLecturers, error: sbErr } = await supabaseAdmin
          .from("lecturers")
          .select("*");
        if (!sbErr && sbLecturers && sbLecturers.length > 0) {
          lecturer = sbLecturers.find(
            (l: any) =>
              l.email?.toLowerCase() === inputIdentifier ||
              l.nidn?.toLowerCase() === inputIdentifier ||
              (l.email && inputIdentifier.startsWith(l.email.split("@")[0].toLowerCase()))
          );
        }
      } catch (e) {
        console.warn("Supabase lecturer login lookup fallback:", e);
      }

      // 2b. Fallback to local dbStore
      if (!lecturer) {
        lecturer = dbStore.lecturers.find(
          (l) =>
            l.email.toLowerCase() === inputIdentifier ||
            l.nidn.toLowerCase() === inputIdentifier ||
            inputIdentifier.startsWith(l.email.split("@")[0].toLowerCase())
        );
      }

      if (!lecturer) {
        return NextResponse.json(
          { error: "Akun Dosen tidak ditemukan di sistem akademik kampus." },
          { status: 404 }
        );
      }

      // Verify password via Supabase Auth (if available) or stored password / default NIDN
      let supabaseAuthOk = false;
      try {
        const { data: authRes, error: authErr } = await supabase.auth.signInWithPassword({
          email: lecturer.email,
          password: inputPassword,
        });
        if (!authErr && authRes?.user) {
          supabaseAuthOk = true;
        }
      } catch (_) {}

      const storedLecturerPassword = dbStore.getLecturerPassword(lecturer.nidn);
      const isPasswordValid =
        supabaseAuthOk ||
        inputPassword === storedLecturerPassword ||
        inputPassword === lecturer.nidn;

      if (!isPasswordValid) {
        return NextResponse.json(
          { error: "Kata sandi salah. Kata sandi default adalah NIDN Dosen." },
          { status: 401 }
        );
      }

      const user = {
        id: lecturer.id,
        email: lecturer.email,
        name: lecturer.name,
        role: "LECTURER" as const,
        identifier: lecturer.nidn,
      };

      const token = await signSessionToken(user, 24);
      const res = NextResponse.json({
        success: true,
        message: `Selamat datang, ${lecturer.name}`,
        user,
        token,
      });
      setSessionCookie(res, token, 24);
      return res;
    }

    // 3. STUDENT AUTHENTICATION (Supabase-first with local dbStore fallback)
    const normalizedNim = inputIdentifier.replace(/@student\.ug\.ac\.id$/i, "");
    let student = null;

    // 3a. Try Supabase first
    try {
      const { data: sbStudent, error: sbErr } = await supabaseAdmin
        .from("students")
        .select("*")
        .ilike("nim", normalizedNim)
        .maybeSingle();
      if (!sbErr && sbStudent) {
        student = sbStudent;
      }
    } catch (e) {
      console.warn("Supabase student login lookup fallback:", e);
    }

    // 3b. Fallback to local dbStore
    if (!student) {
      student = dbStore.students.find(
        (s) =>
          s.nim.toLowerCase() === inputIdentifier ||
          inputIdentifier === `${s.nim.toLowerCase()}@student.ug.ac.id`
      );
    }

    if (student) {
      // Verify password via Supabase Auth (if configured) or stored password (default is NIM)
      let supabaseAuthOk = false;
      let sbMustChangePassword: boolean | null = null;
      const studentEmail = `${student.nim}@student.ug.ac.id`;

      try {
        const { data: authRes, error: authErr } = await supabase.auth.signInWithPassword({
          email: studentEmail,
          password: inputPassword,
        });
        if (!authErr && authRes?.user) {
          supabaseAuthOk = true;
          const { data: profile } = await supabaseAdmin
            .from("profiles")
            .select("must_change_password")
            .eq("id", authRes.user.id)
            .maybeSingle();
          if (profile && typeof profile.must_change_password === "boolean") {
            sbMustChangePassword = profile.must_change_password;
          }
        }
      } catch (_) {}

      const storedStudentPassword = dbStore.getStudentPassword(student.nim);
      const isPasswordValid = supabaseAuthOk || inputPassword === storedStudentPassword;

      if (!isPasswordValid) {
        return NextResponse.json(
          { error: "Kata sandi salah. Kata sandi default adalah NIM mahasiswa." },
          { status: 401 }
        );
      }

      const user = {
        id: student.id,
        email: studentEmail,
        name: student.name,
        role: "STUDENT" as const,
        identifier: student.nim,
      };

      const mustChangePassword =
        sbMustChangePassword !== null
          ? sbMustChangePassword
          : !dbStore.hasChangedStudentPassword(student.nim) &&
            inputPassword === student.nim;

      const token = await signSessionToken(user, 48);
      const res = NextResponse.json({
        success: true,
        message: `Login Mahasiswa berhasil: ${student.name}`,
        student,
        user,
        token,
        mustChangePassword,
      });
      setSessionCookie(res, token, 48);
      return res;
    }

    return NextResponse.json(
      { error: "Identitas pengguna tidak dikenali di sistem UG Attendance." },
      { status: 404 }
    );
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal memproses login" },
      { status: 500 }
    );
  }
}

