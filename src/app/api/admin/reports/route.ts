import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import { getSession } from "@/lib/auth";

export async function GET(req: Request) {
  try {
    const session = await getSession(req);
    if (!session || (session.role !== "ADMIN" && session.role !== "LECTURER")) {
      return NextResponse.json(
        { error: "Akses ditolak." },
        { status: 403 }
      );
    }

    dbStore.syncFromDisk();
    const { searchParams } = new URL(req.url);
    const classId = searchParams.get("classId");

    if (!classId) {
      return NextResponse.json(
        { error: "Parameter classId wajib disertakan." },
        { status: 400 }
      );
    }

    // 1. Collect all session IDs for this class (Supabase + dbStore)
    const sessionMap = new Map<string, any>();

    try {
      const { data: sbSessions } = await supabaseAdmin
        .from("class_sessions")
        .select("*")
        .eq("class_id", classId)
        .order("meeting_number", { ascending: true });
      if (sbSessions) {
        for (const s of sbSessions) sessionMap.set(s.id, s);
      }
    } catch (e) {
      console.warn("Supabase report sessions fallback:", e);
    }

    for (const localSess of dbStore.sessions) {
      if (localSess.class_id === classId && !sessionMap.has(localSess.id)) {
        sessionMap.set(localSess.id, localSess);
      }
    }

    const sessions = Array.from(sessionMap.values());
    const sessionIds = sessions.map((s) => s.id);

    if (sessionIds.length === 0) {
      return NextResponse.json({
        classId,
        sessions: [],
        attendances: [],
      });
    }

    // 2. Single batch query for all attendances across all sessions of this class
    const attendanceMap = new Map<string, any>();

    try {
      const { data: sbAttendances } = await supabaseAdmin
        .from("attendances")
        .select("*, students(*)")
        .in("session_id", sessionIds);
      if (sbAttendances) {
        for (const att of sbAttendances) {
          attendanceMap.set(`${att.session_id}:${att.student_id}`, att);
        }
      }
    } catch (e) {
      console.warn("Supabase report attendances fallback:", e);
    }

    for (const localAtt of dbStore.attendances) {
      if (sessionIds.includes(localAtt.session_id)) {
        const key = `${localAtt.session_id}:${localAtt.student_id}`;
        if (!attendanceMap.has(key)) {
          attendanceMap.set(key, localAtt);
        }
      }
    }

    return NextResponse.json({
      classId,
      sessions,
      attendances: Array.from(attendanceMap.values()),
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal memuat rekapitulasi presensi" },
      { status: 500 }
    );
  }
}
