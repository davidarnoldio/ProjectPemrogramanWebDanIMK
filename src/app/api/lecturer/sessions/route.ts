import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import { getSession } from "@/lib/auth";
import crypto from "crypto";

export async function GET(req: Request) {
  dbStore.syncFromDisk();
  const authSession = await getSession(req);
  const url = new URL(req.url);
  const requestedLecturerId = url.searchParams.get("lecturerId");
  const effectiveLecturerId =
    authSession?.role === "LECTURER" ? authSession.id : requestedLecturerId;

  // 1. Try Supabase-first query
  try {
    const { data: sbSessions, error } = await supabaseAdmin
      .from("class_sessions")
      .select("*, classes(*, courses(*), lecturers(*))")
      .order("started_at", { ascending: false });

    if (!error && sbSessions && sbSessions.length > 0) {
      // Merge with local dbStore so locally-created sessions are never lost if RLS blocked insert
      const mergedMap = new Map<string, any>();
      for (const s of sbSessions) mergedMap.set(s.id, s);
      for (const s of dbStore.sessions) {
        if (!mergedMap.has(s.id)) {
          const enriched = dbStore.getEnrichedSession(s.id);
          if (enriched) mergedMap.set(s.id, enriched);
        }
      }
      let result = Array.from(mergedMap.values());
      if (effectiveLecturerId) {
        result = result.filter(
          (s: any) => s.classes?.lecturer_id === effectiveLecturerId
        );
      }
      return NextResponse.json(result);
    }
  } catch (e) {
    console.warn("Supabase GET /api/lecturer/sessions fallback:", e);
  }

  // 2. Fallback to local dbStore
  let sessions = dbStore.sessions
    .map((s) => dbStore.getEnrichedSession(s.id))
    .filter(Boolean) as any[];

  if (effectiveLecturerId) {
    sessions = sessions.filter(
      (s) => s.classes?.lecturer_id === effectiveLecturerId
    );
  }

  return NextResponse.json(sessions);
}

export async function POST(req: Request) {
  try {
    dbStore.syncFromDisk();
    const authSession = await getSession(req);
    const body = await req.json();
    const { class_id, meeting_number, topic, custom_room, is_rescheduled } = body;

    if (!class_id || !meeting_number) {
      return NextResponse.json(
        { error: "Kelas dan Nomor Pertemuan wajib diisi" },
        { status: 400 }
      );
    }

    // 1. Look up target class (Supabase-first, fallback dbStore)
    let targetClass: any = null;
    try {
      const { data: sbClass, error: clsErr } = await supabaseAdmin
        .from("classes")
        .select("*, courses(*), lecturers(*)")
        .eq("id", class_id)
        .maybeSingle();
      if (!clsErr && sbClass) targetClass = sbClass;
    } catch (_) {}

    if (!targetClass) {
      targetClass = dbStore.getEnrichedClass(class_id) || dbStore.classes.find((c) => c.id === class_id);
    }

    if (!targetClass) {
      return NextResponse.json({ error: "Jadwal kelas tidak ditemukan" }, { status: 404 });
    }

    if (authSession?.role === "LECTURER" && targetClass.lecturer_id !== authSession.id) {
      return NextResponse.json(
        { error: "Akses ditolak: Anda hanya dapat membuka sesi untuk kelas yang Anda ampu." },
        { status: 403 }
      );
    }

    // 2. Check duplicate OPEN session (Supabase-first, fallback dbStore)
    let duplicateOpen: any = null;
    try {
      const { data: sbDup } = await supabaseAdmin
        .from("class_sessions")
        .select("id")
        .eq("class_id", class_id)
        .eq("meeting_number", Number(meeting_number))
        .eq("status", "OPEN")
        .maybeSingle();
      if (sbDup) duplicateOpen = sbDup;
    } catch (_) {}

    if (!duplicateOpen) {
      duplicateOpen = dbStore.sessions.find(
        (s) =>
          s.class_id === class_id &&
          s.meeting_number === Number(meeting_number) &&
          s.status === "OPEN"
      );
    }

    if (duplicateOpen) {
      return NextResponse.json(
        { error: `Sesi pertemuan ke-${meeting_number} untuk kelas ini masih berstatus OPEN.` },
        { status: 409 }
      );
    }

    const newId = crypto.randomUUID();
    const initialToken = "INITIAL_UG_TOKEN_" + Math.random().toString(36).substring(2, 9);
    const expiresMs = Date.now() + 12000;
    const newSession = {
      id: newId,
      class_id,
      meeting_number: Number(meeting_number),
      topic: topic || `Pertemuan ke-${meeting_number}`,
      custom_room: custom_room || null,
      is_rescheduled: Boolean(is_rescheduled),
      status: "OPEN" as const,
      active_qr_token: initialToken,
      token_expires_at: new Date(expiresMs).toISOString(),
      started_at: new Date().toISOString(),
      ended_at: null,
      created_at: new Date().toISOString(),
    };

    try {
      await supabaseAdmin.from("class_sessions").insert(newSession);
    } catch (e) {
      console.warn("Supabase session insert fallback:", e);
    }

    dbStore.addValidToken(newId, initialToken, expiresMs);
    dbStore.sessions.unshift(newSession);
    dbStore.persist();

    const enriched = dbStore.getEnrichedSession(newId) || {
      ...newSession,
      classes: targetClass,
    };

    return NextResponse.json(
      { message: "Sesi perkuliahan berhasil dibuka", data: enriched },
      { status: 201 }
    );
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal membuat sesi" },
      { status: 500 }
    );
  }
}
