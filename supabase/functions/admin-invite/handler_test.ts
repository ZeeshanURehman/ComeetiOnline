import { assertEquals } from "jsr:@std/assert@1";
import { handleInvite, type InviteDeps } from "./handler.ts";

function deps(opts: { aal?: string; roles?: string[]; inviteError?: boolean } = {}) {
  const calls: string[] = [];
  const d: InviteDeps = {
    getCaller: (jwt) => Promise.resolve(jwt === "valid" ? { id: "admin-1", aal: opts.aal ?? "aal2" } : null),
    rolesOf: () => Promise.resolve(opts.roles ?? ["admin"]),
    invite: (email) => {
      calls.push(`invite:${email}`);
      return Promise.resolve(opts.inviteError ? { error: "exists" } : { userId: "new-1" });
    },
    grantRole: (userId, role) => {
      calls.push(`grant:${userId}:${role}`);
      return Promise.resolve();
    },
    audit: () => {
      calls.push("audit");
      return Promise.resolve();
    },
  };
  return { d, calls };
}

const req = (body: unknown, token = "valid") =>
  new Request("http://localhost/admin-invite", {
    method: "POST",
    headers: { Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });

Deno.test("admins invite staff with a role, and it is audited", async () => {
  const { d, calls } = deps();
  const res = await handleInvite(req({ email: " Reviewer@Example.com ", role: "verification_staff" }), d);
  assertEquals(res.status, 200);
  assertEquals(calls, ["invite:reviewer@example.com", "grant:new-1:verification_staff", "audit"]);
});

Deno.test("only admins with MFA can invite", async () => {
  const cases: [{ aal?: string; roles?: string[] }, number][] = [[{ aal: "aal1" }, 403], [{
    roles: ["editor"],
  }, 403]];
  for (const [opts, status] of cases) {
    const { d, calls } = deps(opts);
    assertEquals((await handleInvite(req({ email: "a@b.co", role: "editor" }), d)).status, status);
    assertEquals(calls, []);
  }
  const { d } = deps();
  assertEquals((await handleInvite(req({ email: "a@b.co", role: "editor" }, "forged"), d)).status, 401);
});

Deno.test("validates the email and role", async () => {
  const { d, calls } = deps();
  assertEquals((await handleInvite(req({ email: "not-an-email", role: "editor" }), d)).status, 400);
  assertEquals((await handleInvite(req({ email: "a@b.co", role: "owner" }), d)).status, 400);
  assertEquals(calls, []);
});

Deno.test("existing accounts are not re-invited or given roles", async () => {
  const { d, calls } = deps({ inviteError: true });
  assertEquals((await handleInvite(req({ email: "a@b.co", role: "editor" }), d)).status, 409);
  assertEquals(calls, ["invite:a@b.co"]);
});
