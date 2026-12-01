// Invites a staff member by email (admins with MFA only). The invitee sets a
// password from the email, then must enrol TOTP on first sign-in.
//
// Request: POST {"email": "...", "role": "support|verification_staff|editor|admin"}

export const ROLES = ["support", "verification_staff", "editor", "admin"] as const;
export type Role = (typeof ROLES)[number];

export interface InviteDeps {
  getCaller(jwt: string): Promise<{ id: string; aal: string } | null>;
  rolesOf(userId: string): Promise<string[]>;
  invite(email: string): Promise<{ userId: string } | { error: string }>;
  grantRole(userId: string, role: Role, grantedBy: string): Promise<void>;
  audit(actorId: string, email: string, role: Role): Promise<void>;
}

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,190}\.[a-z]{2,}$/i;

export async function handleInvite(req: Request, deps: InviteDeps): Promise<Response> {
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });
  const auth = req.headers.get("Authorization") ?? "";
  const jwt = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const caller = jwt ? await deps.getCaller(jwt) : null;
  if (!caller) return json(401, { error: "Please sign in again." });
  if (caller.aal !== "aal2") return json(403, { error: "Two-factor verification is required." });
  if (!(await deps.rolesOf(caller.id)).includes("admin")) return json(403, { error: "Not allowed" });

  let email = "";
  let role = "";
  try {
    const body = await req.json();
    email = String(body.email ?? "").trim().toLowerCase();
    role = String(body.role ?? "");
  } catch (_) {
    // validated below
  }
  if (!EMAIL.test(email)) return json(400, { error: "Enter a valid email address." });
  if (!(ROLES as readonly string[]).includes(role)) return json(400, { error: "Choose a role." });

  const invited = await deps.invite(email);
  if ("error" in invited) return json(409, { error: invited.error });

  await deps.grantRole(invited.userId, role as Role, caller.id);
  await deps.audit(caller.id, email, role as Role);
  return json(200, { invited: true, user_id: invited.userId });
}
