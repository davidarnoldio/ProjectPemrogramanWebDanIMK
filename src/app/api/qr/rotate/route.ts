import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import crypto from "crypto";

const QR_SECRET_KEY =
  process.env.QR_SECRET_KEY || "ug_attendance_super_secret_dynamic_qr_key_2026";

export async function POST(req: Request) {
  try {
    dbStore.syncFromDisk();
    const body = await req.json();
    const { sessionId } = body;

    if (!sessionId) {
      return NextResponse.json({ error: "Session ID wajib dikirim" }, { status: 400 });
    }

    // 1. Verify session exists (Supabase-first, fallback dbStore)
    let existsInSupabase = false;
    try {
      const { data } = await supabaseAdmin
        .from("class_sessions")
        .select("id")
        .eq("id", sessionId)
        .maybeSingle();
      if (data) existsInSupabase = true;
    } catch (_) {}

    const sessionIdx = dbStore.sessions.findIndex((s) => s.id === sessionId);
    if (!existsInSupabase && sessionIdx === -1) {
      return NextResponse.json(
        { error: "Sesi perkuliahan tidak ditemukan" },
        { status: 404 }
      );
    }

    // 2. Generate unique cryptographic HMAC-SHA256 token
    const timestamp = Date.now();
    const randomSalt = crypto.randomBytes(16).toString("hex");
    const payload = `${sessionId}:${timestamp}:${randomSalt}`;

    const hmacToken = crypto
      .createHmac("sha256", QR_SECRET_KEY)
      .update(payload)
      .digest("hex");

    // 3. Token validity: 12 seconds (5s rotation + generous camera scan & network latency buffer)
    const expiresTimestamp = timestamp + 12000;
    const expiresAt = new Date(expiresTimestamp).toISOString();

    // 4. Register in rolling valid tokens store
    dbStore.addValidToken(sessionId, hmacToken, expiresTimestamp);

    // 5. Update class_sessions in Supabase
    try {
      await supabaseAdmin
        .from("class_sessions")
        .update({
          status: "OPEN",
          active_qr_token: hmacToken,
          token_expires_at: expiresAt,
        })
        .eq("id", sessionId);
    } catch (dbErr) {
      console.warn("Supabase session token update fallback:", dbErr);
    }

    // 6. Update in-memory store if present
    if (sessionIdx !== -1) {
      dbStore.sessions[sessionIdx].status = "OPEN";
      dbStore.sessions[sessionIdx].active_qr_token = hmacToken;
      dbStore.sessions[sessionIdx].token_expires_at = expiresAt;
      dbStore.persist();
    }

    return NextResponse.json({
      success: true,
      sessionId,
      token: hmacToken,
      expiresAt,
      validitySeconds: 12,
      rotationIntervalSeconds: 5,
      timestamp,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal merotasi token QR" },
      { status: 500 }
    );
  }
}
