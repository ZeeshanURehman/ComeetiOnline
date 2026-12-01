// CNIC number handling. The number itself is never stored or logged: only a
// keyed hash (to stop one CNIC verifying several accounts) and the last 4
// digits (for staff reference).

/** "12345-1234567-1" or "1234512345671" -> 13 digits, else null. */
export function normalizeCnic(input: string): string | null {
  const trimmed = input.trim();
  if (!/^\d{5}-?\d{7}-?\d$/.test(trimmed)) return null;
  const digits = trimmed.replace(/-/g, "");
  if (/^(\d)\1{12}$/.test(digits)) return null; // 0000000000000 and similar
  return digits;
}

/** HMAC-SHA256 of the 13 digits with a server-only key, as lowercase hex. */
export async function cnicHash(key: string, digits: string): Promise<string> {
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(key),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", cryptoKey, new TextEncoder().encode(digits));
  return Array.from(new Uint8Array(mac), (b) => b.toString(16).padStart(2, "0")).join("");
}
