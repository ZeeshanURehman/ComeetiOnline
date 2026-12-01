// CNIC image viewer for staff. The only way to open identity documents:
// checks the caller is verification staff or admin with an MFA session,
// logs each file opened, and returns signed URLs that expire in 60 seconds.
//
// Request: POST {"submission_id": "<uuid>"} with the staff member's JWT.
// Response: 200 {"front_url", "back_url", "expires_in": 60} or {"error"}.

export const URL_TTL_SECONDS = 60;
const REVIEW_ROLES = new Set(["verification_staff", "admin"]);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export interface Caller {
  id: string;
  /** Authenticator assurance level from the verified JWT ("aal1" or "aal2"). */
  aal: string;
}

export interface ViewDeps {
  /** Verifies the JWT with Supabase Auth; null if invalid. */
  getCaller(jwt: string): Promise<Caller | null>;
  rolesOf(userId: string): Promise<string[]>;
  paths(submissionId: string): Promise<{ front: string | null; back: string | null } | null>;
  signedUrl(path: string, ttlSeconds: number): Promise<string>;
  logView(staffId: string, submissionId: string, file: "front" | "back", ip: string | null): Promise<void>;
}

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

/** Reads the "aal" claim of a JWT that Supabase Auth has already verified. */
export function aalFromJwt(jwt: string): string {
  try {
    const payload = jwt.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = payload + "=".repeat((4 - (payload.length % 4)) % 4);
    return String(JSON.parse(atob(padded)).aal ?? "");
  } catch (_) {
    return "";
  }
}

export async function handleIdentityView(req: Request, deps: ViewDeps): Promise<Response> {
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  const auth = req.headers.get("Authorization") ?? "";
  const jwt = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const caller = jwt ? await deps.getCaller(jwt) : null;
  if (!caller) return json(401, { error: "Please sign in again." });
  if (caller.aal !== "aal2") return json(403, { error: "Two-factor verification is required." });

  const roles = await deps.rolesOf(caller.id);
  if (!roles.some((r) => REVIEW_ROLES.has(r))) return json(403, { error: "Not allowed" });

  let submissionId = "";
  try {
    submissionId = String((await req.json()).submission_id ?? "");
  } catch (_) {
    // fall through to validation
  }
  if (!UUID.test(submissionId)) return json(400, { error: "Invalid submission" });

  const paths = await deps.paths(submissionId);
  if (!paths) return json(404, { error: "Submission not found" });
  if (!paths.front || !paths.back) {
    return json(410, { error: "The images were deleted after the retention period." });
  }

  const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || null;
  // Log before handing out the links: a view is recorded even if it fails later.
  await deps.logView(caller.id, submissionId, "front", ip);
  await deps.logView(caller.id, submissionId, "back", ip);

  return json(200, {
    front_url: await deps.signedUrl(paths.front, URL_TTL_SECONDS),
    back_url: await deps.signedUrl(paths.back, URL_TTL_SECONDS),
    expires_in: URL_TTL_SECONDS,
  });
}
