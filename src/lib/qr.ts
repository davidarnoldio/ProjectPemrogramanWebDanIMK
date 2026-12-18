import crypto from "crypto";

function getQrSecretKey(): string {
  return (
    process.env.QR_SECRET_KEY ||
    process.env.SESSION_SECRET ||
    process.env.SUPABASE_SERVICE_ROLE_KEY ||
    "ug_attendance_dev_local_qr_key"
  );
}

/**
 * Generates a compact, stateless HMAC-SHA256 rolling QR token (<exp36>.<nonce>.<sig32>)
 * that can be verified across any Vercel serverless instance without shared memory.
 */
export function generateStatelessQrToken(
  sessionId: string,
  expiresTimestampMs: number
): string {
  const expBase36 = Math.floor(expiresTimestampMs).toString(36);
  const nonce = crypto.randomBytes(4).toString("hex");
  const payload = `${sessionId}:${expBase36}:${nonce}`;
  const sig = crypto
    .createHmac("sha256", getQrSecretKey())
    .update(payload)
    .digest("hex")
    .slice(0, 32);

  return `${expBase36}.${nonce}.${sig}`;
}

/**
 * Statelesly verifies HMAC signature and expiration timestamp of a rolling QR token.
 */
export function verifyStatelessQrToken(
  sessionId: string,
  token: string,
  graceBufferMs = 4000
): boolean {
  if (!token || typeof token !== "string" || !token.includes(".")) {
    return false;
  }

  const parts = token.split(".");
  if (parts.length !== 3) return false;

  const [expBase36, nonce, sig] = parts;
  if (!expBase36 || !nonce || !sig || sig.length !== 32) return false;

  const expiresTimestampMs = parseInt(expBase36, 36);
  if (!Number.isFinite(expiresTimestampMs)) return false;

  const payload = `${sessionId}:${expBase36}:${nonce}`;
  const expectedSig = crypto
    .createHmac("sha256", getQrSecretKey())
    .update(payload)
    .digest("hex")
    .slice(0, 32);

  try {
    const sigBuf = Buffer.from(sig, "utf8");
    const expectedBuf = Buffer.from(expectedSig, "utf8");
    if (sigBuf.length !== expectedBuf.length) return false;
    if (!crypto.timingSafeEqual(sigBuf, expectedBuf)) return false;
  } catch {
    return false;
  }

  return Date.now() <= expiresTimestampMs + graceBufferMs;
}
