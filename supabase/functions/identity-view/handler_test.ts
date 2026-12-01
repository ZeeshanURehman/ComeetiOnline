import { assert, assertEquals } from "jsr:@std/assert@1";
import { aalFromJwt, handleIdentityView, URL_TTL_SECONDS, type ViewDeps } from "./handler.ts";

const SUB = "5b000000-0000-0000-0000-000000000005";

function jwtWith(claims: Record<string, unknown>): string {
  const b64 = (o: unknown) =>
    btoa(JSON.stringify(o)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
  return `${b64({ alg: "HS256" })}.${b64(claims)}.sig`;
}

function deps(opts: { aal?: string; roles?: string[]; files?: boolean } = {}) {
  const logged: string[] = [];
  const signed: { path: string; ttl: number }[] = [];
  const d: ViewDeps = {
    getCaller: (jwt) => Promise.resolve(jwt === "valid" ? { id: "staff-1", aal: opts.aal ?? "aal2" } : null),
    rolesOf: () => Promise.resolve(opts.roles ?? ["verification_staff"]),
    paths: (id) =>
      Promise.resolve(
        id === SUB
          ? (opts.files ?? true)
            ? { front: "u/s/front.jpg", back: "u/s/back.jpg" }
            : { front: null, back: null }
          : null,
      ),
    signedUrl: (path, ttl) => {
      signed.push({ path, ttl });
      return Promise.resolve(`https://storage.test/${path}?token=x`);
    },
    logView: (staff, sub, file, ip) => {
      logged.push(`${staff}:${sub}:${file}:${ip}`);
      return Promise.resolve();
    },
  };
  return { d, logged, signed };
}

const request = (body: unknown, token: string | null = "valid") =>
  new Request("http://localhost/identity-view", {
    method: "POST",
    headers: {
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      "x-forwarded-for": "203.0.113.7, 10.0.0.1",
    },
    body: JSON.stringify(body),
  });

Deno.test("verification staff with MFA get 60-second links, and both views are logged", async () => {
  const { d, logged, signed } = deps();
  const res = await handleIdentityView(request({ submission_id: SUB }), d);
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("Cache-Control"), "no-store");
  const body = await res.json();
  assertEquals(body.expires_in, 60);
  assert(body.front_url.includes("front.jpg") && body.back_url.includes("back.jpg"));
  assertEquals(signed.map((s) => s.ttl), [URL_TTL_SECONDS, URL_TTL_SECONDS]);
  assertEquals(logged, [`staff-1:${SUB}:front:203.0.113.7`, `staff-1:${SUB}:back:203.0.113.7`]);
});

Deno.test("sessions without MFA are refused", async () => {
  const { d, logged, signed } = deps({ aal: "aal1" });
  assertEquals((await handleIdentityView(request({ submission_id: SUB }), d)).status, 403);
  assertEquals(logged.length + signed.length, 0);
});

Deno.test("editors and support staff cannot open CNIC images", async () => {
  for (const role of ["editor", "support"]) {
    const { d, signed } = deps({ roles: [role] });
    assertEquals((await handleIdentityView(request({ submission_id: SUB }), d)).status, 403, role);
    assertEquals(signed.length, 0);
  }
});

Deno.test("admins can open CNIC images", async () => {
  const { d } = deps({ roles: ["admin"] });
  assertEquals((await handleIdentityView(request({ submission_id: SUB }), d)).status, 200);
});

Deno.test("requires a valid sign-in", async () => {
  const { d } = deps();
  assertEquals((await handleIdentityView(request({ submission_id: SUB }, null), d)).status, 401);
  assertEquals((await handleIdentityView(request({ submission_id: SUB }, "forged"), d)).status, 401);
});

Deno.test("bad, unknown and purged submissions", async () => {
  const { d } = deps();
  assertEquals((await handleIdentityView(request({ submission_id: "../etc" }), d)).status, 400);
  assertEquals(
    (await handleIdentityView(request({ submission_id: "00000000-0000-0000-0000-000000000000" }), d)).status,
    404,
  );
  const purged = deps({ files: false });
  assertEquals((await handleIdentityView(request({ submission_id: SUB }), purged.d)).status, 410);
  assertEquals(purged.signed.length, 0);
});

Deno.test("reads the aal claim from a JWT", () => {
  assertEquals(aalFromJwt(jwtWith({ sub: "x", aal: "aal2" })), "aal2");
  assertEquals(aalFromJwt(jwtWith({ sub: "x" })), "");
  assertEquals(aalFromJwt("garbage"), "");
});
