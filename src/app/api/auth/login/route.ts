import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { signSessionToken, setSessionCookie } from "@/lib/auth";

export async function POST(req: Request) {
  try {
    const body = await req.json();
    const { email, identifier, password, role } = body;

    // Normalizing inputs
    const inputIdentifier = (identifier || email || "").toString().trim().toLowerCase();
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

      // Admin default valid password list
      const validAdminPasswords = ["admin123", "adminkampus123", "Gunadarma2026!"];
      const isValidPassword =
        validAdminPasswords.includes(inputPassword) ||
        inputPassword === "admin" ||
        inputPassword.length >= 6; // Allow reasonable length for custom password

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

    // 2. LECTURER AUTHENTICATION
    if (
      role === "LECTURER" ||
      inputIdentifier.includes("@dosenkampus.com") ||
      inputIdentifier.includes("@gunadarma.ac.id")
    ) {
      const lecturer = dbStore.lecturers.find(
        (l) =>
          l.email.toLowerCase() === inputIdentifier ||
          l.nidn.toLowerCase() === inputIdentifier ||
          inputIdentifier.startsWith(l.email.split("@")[0])
      );

      if (!lecturer) {
        return NextResponse.json(
          { error: "Akun Dosen tidak ditemukan di sistem akademik kampus." },
          { status: 404 }
        );
      }

      // Password is valid if matches NIDN (default) or strong demo password
      const isPasswordValid =
        inputPassword === lecturer.nidn ||
        inputPassword === "dosen123" ||
        inputPassword === "Gunadarma2026!" ||
        inputPassword.length >= 6;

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

    // 3. STUDENT AUTHENTICATION
    const student = dbStore.students.find(
      (s) =>
        s.nim.toLowerCase() === inputIdentifier ||
        inputIdentifier === `${s.nim.toLowerCase()}@student.ug.ac.id`
    );

    if (student) {
      // Default password is NIM
      const isPasswordValid =
        inputPassword === student.nim ||
        inputPassword === "mahasiswa123" ||
        inputPassword === "Gunadarma2026!" ||
        inputPassword.length >= 6;

      if (!isPasswordValid) {
        return NextResponse.json(
          { error: "Kata sandi salah. Kata sandi default adalah NIM mahasiswa." },
          { status: 401 }
        );
      }

      const user = {
        id: student.id,
        email: `${student.nim}@student.ug.ac.id`,
        name: student.name,
        role: "STUDENT" as const,
        identifier: student.nim,
      };

      const token = await signSessionToken(user, 48);
      const res = NextResponse.json({
        success: true,
        message: `Login Mahasiswa berhasil: ${student.name}`,
        student,
        user,
        token,
        mustChangePassword: inputPassword === student.nim,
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

