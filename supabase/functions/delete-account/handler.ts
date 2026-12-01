// Deletes the caller's own account (Google Play and privacy requirement).
//
// Request: POST {"confirm": "DELETE"} with the user's JWT. The session must
// have been re-verified with a WhatsApp code in the last 10 minutes (the app
// asks for one first), so a stolen or left-open session cannot delete the
// account on its own.
//
// Removes: profile picture, CNIC images, the auth user (and with it the
// profile, CNIC records and notifications). Keeps: participations with the
// user removed (for results integrity) and the audit log.

export const REVERIFY_WINDOW_SECONDS = 10 * 60;

export interface Caller {
  id: string;
  /** Unix seconds of the most recent code verification in this session. */
  lastOtpAt: number | null;
}

export interface DeleteDeps {
  getCaller(jwt: string): Promise<Caller | null>;
  isStaff(userId: string): Promise<boolean>;
  listFiles(bucket: "avatars" | "identity-documents", userId: string): Promise<string[]>;
  removeFiles(bucket: "avatars" | "identity-documents", paths: string[]): Promise<void>;
  recordDeletion(userId: string): Promise<void>;
  deleteUser(userId: string): Promise<void>;
  now(): number;
}

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

/** Most recent OTP time from a verified JWT's "amr" claim, if any. */
export function lastOtpFromJwt(jwt: string): number | null {
  try {
    const payload = jwt.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    const claims = JSON.parse(atob(payload + "=".repeat((4 - (payload.length % 4)) % 4)));
    const otp = (claims.amr ?? [])
      .filter((a: { method?: string }) => a.method === "otp" || a.method === "sms")
      .map((a: { timestamp?: number }) => Number(a.timestamp) || 0);
    return otp.length ? Math.max(...otp) : null;
  } catch (_) {
    return null;
  }
}

export async function handleDeleteAccount(req: Request, deps: DeleteDeps): Promise<Response> {
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  const auth = req.headers.get("Authorization") ?? "";
  const jwt = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const caller = jwt ? await deps.getCaller(jwt) : null;
  if (!caller) return json(401, { error: "Please sign in again." });

  let confirm = "";
  try {
    confirm = String((await req.json()).confirm ?? "");
  } catch (_) {
    // validated below
  }
  if (confirm !== "DELETE") return json(400, { error: "Confirm that you want to delete your account." });

  if (!caller.lastOtpAt || deps.now() - caller.lastOtpAt > REVERIFY_WINDOW_SECONDS) {
    return json(403, { error: "For your security, confirm the WhatsApp code again before deleting." });
  }
  if (await deps.isStaff(caller.id)) {
    return json(403, { error: "Staff accounts are removed by an administrator." });
  }

  for (const bucket of ["avatars", "identity-documents"] as const) {
    const files = await deps.listFiles(bucket, caller.id);
    if (files.length) await deps.removeFiles(bucket, files);
  }
  await deps.recordDeletion(caller.id);
  await deps.deleteUser(caller.id);
  return json(200, { deleted: true });
}
