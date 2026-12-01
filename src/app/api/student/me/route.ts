import { NextResponse } from "next/server";
import { dbStore } from "@/lib/store";
import { supabaseAdmin } from "@/lib/supabase";
import { getSession } from "@/lib/auth";

export async function GET(req: Request) {
  const session = await getSession(req);
  if (!session) {
    return NextResponse.json(
      { error: "Sesi tidak valid. Silakan login terlebih dahulu." },
      { status: 401 }
    );
  }

  const url = new URL(req.url);
  const requestedNim = url.searchParams.get("nim");
  const nim = session.role === "STUDENT" ? session.identifier : requestedNim;

  if (!nim) {
    return NextResponse.json({ error: "NIM Mahasiswa wajib disertakan" }, { status: 400 });
  }

  if (session.role === "STUDENT" && requestedNim && requestedNim !== session.identifier) {
    return NextResponse.json(
      { error: "Akses ditolak: Anda hanya dapat melihat data akun sendiri." },
      { status: 403 }
    );
  }

  dbStore.syncFromDisk();

  // 1. Try Supabase-first full query
  let student: any = null;
  let schedules: any[] = [];
  let sessions: any[] = [];
  let attendances: any[] = [];
  let fromSupabase = false;

  try {
    const { data: sbStudent, error: stErr } = await supabaseAdmin
      .from("students")
      .select("*")
      .ilike("nim", nim)
      .maybeSingle();

    if (!stErr && sbStudent) {
      student = sbStudent;
      fromSupabase = true;

      const [enrollRes, allClassesRes, attRes] = await Promise.all([
        supabaseAdmin
          .from("course_enrollments")
          .select("class_id")
          .eq("student_id", student.id),
        supabaseAdmin
          .from("classes")
          .select("*, courses(*), lecturers(*)"),
        supabaseAdmin
          .from("attendances")
          .select("*")
          .eq("student_id", student.id)
          .order("scanned_at", { ascending: false }),
      ]);

      const enrolledIds = new Set(
        (enrollRes.data || []).map((e: any) => e.class_id)
      );
      schedules = (allClassesRes.data || []).filter(
        (c: any) =>
          enrolledIds.has(c.id) ||
          (c.class_name &&
            student.class_group &&
            c.class_name.toLowerCase() === student.class_group.toLowerCase())
      );

      const classIds = schedules.map((s: any) => s.id);
      if (classIds.length > 0) {
        const { data: sbSessions } = await supabaseAdmin
          .from("class_sessions")
          .select("*, classes(*, courses(*), lecturers(*))")
          .in("class_id", classIds)
          .order("started_at", { ascending: false });
        sessions = sbSessions || [];
      }

      attendances = attRes.data || [];
    }
  } catch (e) {
    console.warn("Supabase /api/student/me fallback to local store:", e);
  }

  // 2. Fallback to local dbStore when Supabase is offline or student only in local store
  if (!fromSupabase) {
    student = dbStore.students.find((s) => s.nim.toLowerCase() === nim.toLowerCase());
    if (!student) {
      return NextResponse.json({ error: "Mahasiswa tidak ditemukan" }, { status: 404 });
    }

    const enrolledClassIds = dbStore.enrollments
      .filter((e) => e.student_id === student.id)
      .map((e) => e.class_id);

    schedules = dbStore.classes
      .filter(
        (c) =>
          enrolledClassIds.includes(c.id) ||
          c.class_name.toLowerCase() === student.class_group.toLowerCase()
      )
      .map((c) => dbStore.getEnrichedClass(c.id)!);

    const classIds = schedules.map((s) => s.id);
    sessions = dbStore.sessions
      .filter((sess) => classIds.includes(sess.class_id))
      .map((sess) => dbStore.getEnrichedSession(sess.id)!);

    attendances = dbStore.attendances.filter((a) => a.student_id === student.id);
  }

  // 3. Attendance stats (count HADIR, IZIN, SAKIT across completed or recorded sessions)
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
