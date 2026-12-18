import { NextResponse } from "next/server";

export interface SessionUser {
  id: string;
  email: string;
  name: string;
  role: "ADMIN" | "LECTURER" | "STUDENT";
  identifier?: string; // NIDN or NIM
  exp: number; // Unix timestamp in ms
}

const SESSION_SECRET =
  process.env.SESSION_SECRET ||
  process.env.QR_SECRET_KEY ||
  process.env.SUPABASE_SERVICE_ROLE_KEY ||
  "ug_attendance_dev_local_session_key";

export const COOKIE_NAME = "ug_session";

function base64UrlEncode(data: Uint8Array): string {
  let str = "";
  for (let i = 0; i < data.length; i++) {
    str += String.fromCharCode(data[i]);
  }
  return btoa(str).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function base64UrlDecode(str: string): Uint8Array {
  let b64 = str.replace(/-/g, "+").replace(/_/g, "/");
  while (b64.length % 4) {
    b64 += "=";
  }
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function getHmacKey(): Promise<CryptoKey> {
  const encoder = new TextEncoder();
  return await crypto.subtle.importKey(
    "raw",
    encoder.encode(SESSION_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

/**
 * Sign a new session token (JWT-style HMAC-SHA256)
 */
export async function signSessionToken(
  user: Omit<SessionUser, "exp">,
  expiresInHours = 24
): Promise<string> {
  const exp = Date.now() + expiresInHours * 60 * 60 * 1000;
  const payload: SessionUser = { ...user, exp };

  const encoder = new TextEncoder();
  const payloadBytes = encoder.encode(JSON.stringify(payload));
  const encodedPayload = base64UrlEncode(payloadBytes);

  const key = await getHmacKey();
  const sigBuffer = await crypto.subtle.sign("HMAC", key, encoder.encode(encodedPayload));
  const encodedSig = base64UrlEncode(new Uint8Array(sigBuffer));

  return `${encodedPayload}.${encodedSig}`;
}

/**
 * Verify and decode an HMAC-SHA256 session token
 */
export async function verifySessionToken(token: string): Promise<SessionUser | null> {
  try {
    if (!token || !token.includes(".")) return null;
    const [encodedPayload, encodedSig] = token.split(".");
    if (!encodedPayload || !encodedSig) return null;

    const encoder = new TextEncoder();
    const key = await getHmacKey();
    const sigBytes = base64UrlDecode(encodedSig);

    const isValid = await crypto.subtle.verify(
      "HMAC",
      key,
      sigBytes as unknown as BufferSource,
      encoder.encode(encodedPayload)
    );

    if (!isValid) return null;

    const payloadJson = new TextDecoder().decode(base64UrlDecode(encodedPayload));
    const user: SessionUser = JSON.parse(payloadJson);

    // Expiration check
    if (Date.now() > user.exp) {
      return null;
    }

    return user;
  } catch (err) {
    return null;
  }
}

/**
 * Extract and verify session from request (cookies or Authorization header)
 */
export async function getSession(req: Request): Promise<SessionUser | null> {
  // 1. Try Cookie header
  const cookieHeader = req.headers.get("cookie") || "";
  const match = cookieHeader.match(new RegExp(`(?:^|;\\s*)${COOKIE_NAME}=([^;]+)`));
  const cookieToken = match ? decodeURIComponent(match[1]) : null;

  if (cookieToken) {
    const user = await verifySessionToken(cookieToken);
    if (user) return user;
  }

  // 2. Try Authorization: Bearer <token>
  const authHeader = req.headers.get("authorization") || "";
  if (authHeader.startsWith("Bearer ")) {
    const bearerToken = authHeader.substring(7).trim();
    const user = await verifySessionToken(bearerToken);
    if (user) return user;
  }

  return null;
}

/**
 * Attach HTTP-only session cookie to response
 */
export function setSessionCookie(
  res: NextResponse,
  token: string,
  expiresInHours = 24
): void {
  res.cookies.set({
    name: COOKIE_NAME,
    value: token,
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: expiresInHours * 60 * 60,
  });
}

/**
 * Clear session cookie on logout
 */
export function clearSessionCookie(res: NextResponse): void {
  res.cookies.set({
    name: COOKIE_NAME,
    value: "",
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: 0,
  });
}
