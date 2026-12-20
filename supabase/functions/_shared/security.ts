/**
 * Shared security helpers for Supabase Edge Functions.
 */

const LOCAL_SANDBOX_HOSTS = new Set([
  "localhost",
  "127.0.0.1",
  "kong",
  "10.0.2.2",
  "::1",
]);

/**
 * Constant-time string comparison to prevent timing side-channel attacks on
 * webhook tokens, bearer secrets, and HMAC signatures.
 */
export function timingSafeEqual(a: string, b: string): boolean {
  const encoder = new TextEncoder();
  const aBytes = encoder.encode(a);
  const bBytes = encoder.encode(b);
  if (aBytes.length !== bBytes.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < aBytes.length; i++) {
    diff |= aBytes[i] ^ bBytes[i];
  }
  return diff === 0;
}

/**
 * Returns true only when SUPABASE_URL resolves to a known local Docker/dev host.
 * Never returns true for empty/malformed URLs or hosted cloud domains.
 */
export function isLocalSandbox(supabaseUrl: string): boolean {
  if (!supabaseUrl) return false;
  try {
    const parsed = new URL(supabaseUrl);
    return LOCAL_SANDBOX_HOSTS.has(parsed.hostname.toLowerCase());
  } catch {
    return false;
  }
}
