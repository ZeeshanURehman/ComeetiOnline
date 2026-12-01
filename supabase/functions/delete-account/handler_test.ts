import { assertEquals } from "jsr:@std/assert@1";
import { type DeleteDeps, handleDeleteAccount, lastOtpFromJwt, REVERIFY_WINDOW_SECONDS } from "./handler.ts";

const NOW = 1_800_000_000;

function deps(opts: { lastOtpAt?: number | null; staff?: boolean } = {}) {
  const calls: string[] = [];
  const d: DeleteDeps = {
    getCaller: (jwt) =>
      Promise.resolve(
        jwt === "valid"
          ? { id: "u1", lastOtpAt: opts.lastOtpAt === undefined ? NOW - 60 : opts.lastOtpAt }
          : null,
      ),
    isStaff: () => Promise.resolve(opts.staff ?? false),
    listFiles: (bucket) =>
      Promise.resolve(bucket === "avatars" ? ["u1/avatar-1.jpg"] : ["u1/s1/front.jpg", "u1/s1/back.jpg"]),
    removeFiles: (bucket, paths) => {
      calls.push(`remove:${bucket}:${paths.length}`);
      return Promise.resolve();
    },
    recordDeletion: () => {
      calls.push("record");
      return Promise.resolve();
    },
    deleteUser: () => {
      calls.push("deleteUser");
      return Promise.resolve();
    },
    now: () => NOW,
  };
  return { d, calls };
}

const req = (body: unknown, token: string | null = "valid") =>
  new Request("http://localhost/delete-account", {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: JSON.stringify(body),
  });

Deno.test("deletes files, records the deletion, then removes the user", async () => {
  const { d, calls } = deps();
  const res = await handleDeleteAccount(req({ confirm: "DELETE" }), d);
  assertEquals(res.status, 200);
  assertEquals(calls, ["remove:avatars:1", "remove:identity-documents:2", "record", "deleteUser"]);
});

Deno.test("needs a WhatsApp code confirmed in the last 10 minutes", async () => {
  for (const lastOtpAt of [null, NOW - REVERIFY_WINDOW_SECONDS - 1]) {
    const { d, calls } = deps({ lastOtpAt });
    assertEquals((await handleDeleteAccount(req({ confirm: "DELETE" }), d)).status, 403);
    assertEquals(calls, []);
  }
});

Deno.test("needs explicit confirmation and a valid session", async () => {
  const { d, calls } = deps();
  assertEquals((await handleDeleteAccount(req({}), d)).status, 400);
  assertEquals((await handleDeleteAccount(req({ confirm: "DELETE" }, null), d)).status, 401);
  assertEquals(calls, []);
});

Deno.test("staff accounts cannot delete themselves here", async () => {
  const { d, calls } = deps({ staff: true });
  assertEquals((await handleDeleteAccount(req({ confirm: "DELETE" }), d)).status, 403);
  assertEquals(calls, []);
});

Deno.test("reads the latest OTP time from the JWT", () => {
  const b64 = (o: unknown) => btoa(JSON.stringify(o)).replace(/=+$/, "");
  const jwt = `${b64({})}.${
    b64({ amr: [{ method: "otp", timestamp: 100 }, { method: "otp", timestamp: 200 }] })
  }.s`;
  assertEquals(lastOtpFromJwt(jwt), 200);
  assertEquals(lastOtpFromJwt(`${b64({})}.${b64({ amr: [{ method: "password", timestamp: 5 }] })}.s`), null);
});
