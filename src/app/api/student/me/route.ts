import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { getSession } from "@/lib/auth";

export async function GET(req: Request) {
  const session = await getSession(req);
  if (!session) {
    return NextResponse.json({ error: "Sesi tidak valid. Silakan login terlebih dahulu." }, { status: 401 });
  }

  const url = new URL(req.url);
  const requestedNim = url.searchParams.get("nim");
  const nim = session.role === "STUDENT" ? session.identifier : requestedNim;

  if (!nim) {
    return NextResponse.json({ error: "NIM Mahasiswa wajib disertakan" }, { status: 400 });
  }

  if (session.role === "STUDENT" && requestedNim && requestedNim !== session.identifier) {
    return NextResponse.json({ error: "Akses ditolak: Anda hanya dapat melihat data akun sendiri." }, { status: 403 });
  }

  const student = dbStore.students.find((s) => s.nim === nim);
  if (!student) {
    return NextResponse.json({ error: "Mahasiswa tidak ditemukan" }, { status: 404 });
  }

  // Find enrolled class IDs
  const enrolledClassIds = dbStore.enrollments
    .filter((e) => e.student_id === student.id)
    .map((e) => e.class_id);

  // Get enrolled class schedules with course and lecturer info
  const schedules = dbStore.classes
    .filter((c) => enrolledClassIds.includes(c.id) || c.class_name === student.class_group)
    .map((c) => dbStore.getEnrichedClass(c.id)!);

  // Get sessions for these classes
  const classIds = schedules.map((s) => s.id);
  const sessions = dbStore.sessions
    .filter((sess) => classIds.includes(sess.class_id))
    .map((sess) => dbStore.getEnrichedSession(sess.id)!);

  // Get student attendances
  const attendances = dbStore.attendances.filter((a) => a.student_id === student.id);

  // Attendance stats (count HADIR, IZIN, SAKIT across completed or recorded sessions)
  const closedSessionsCount = sessions.filter((s) => s.status === "CLOSED").length;
  const recordedSessionIds = new Set(attendances.map((a) => a.session_id));
  const totalEvaluatedSessions = Math.max(closedSessionsCount, recordedSessionIds.size);
  const presentCount = attendances.filter((a) => a.status === "HADIR").length;
  const excusedCount = attendances.filter(
    (a) => a.status === "IZIN" || a.status === "SAKIT"
  ).length;
  const attendanceRate =
    totalEvaluatedSessions === 0
      ? 0
      : Math.round(((presentCount + excusedCount) / totalEvaluatedSessions) * 100);

  // Open sessions available right now for scanning
  const activeSessions = sessions.filter((s) => s.status === "OPEN");

  return NextResponse.json({
    student,
    schedules,
    sessions,
    attendances,
    activeSessions,
    stats: {
      totalCourses: schedules.length,
      totalPresent: presentCount,
      attendanceRate: Math.min(attendanceRate, 100),
    },
  });
}
