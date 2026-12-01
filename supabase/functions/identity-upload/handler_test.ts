import { assert, assertEquals } from "jsr:@std/assert@1";
import { DbError, handleIdentityUpload, type UploadDeps } from "./handler.ts";
import { hasMetadata } from "./image.ts";
import { contains, jpeg, png, SECRET_GPS } from "./fixtures_test_util.ts";

const USER = "c1000000-0000-0000-0000-000000000001";

interface Calls {
  uploads: { path: string; bytes: Uint8Array; contentType: string }[];
  removed: string[][];
  recorded: Parameters<UploadDeps["record"]>[0][];
  prechecks: string[];
}

function deps(overrides: Partial<UploadDeps> = {}): { deps: UploadDeps; calls: Calls } {
  const calls: Calls = { uploads: [], removed: [], recorded: [], prechecks: [] };
  return {
    calls,
    deps: {
      hashKey: "test-hash-key-0123456789-0123456789",
      getUserId: (jwt) => Promise.resolve(jwt === "valid-token" ? USER : null),
      precheck: (_u, hash) => {
        calls.prechecks.push(hash);
        return Promise.resolve();
      },
      upload: (path, bytes, contentType) => {
        calls.uploads.push({ path, bytes, contentType });
        return Promise.resolve();
      },
      remove: (paths) => {
        calls.removed.push(paths);
        return Promise.resolve();
      },
      record: (args) => {
        calls.recorded.push(args);
        return Promise.resolve(1);
      },
      newId: () => "5ub00000-0000-0000-0000-000000000001",
      ...overrides,
    },
  };
}

function request(opts: {
  token?: string | null;
  cnic?: string;
  consent?: string;
  front?: Uint8Array | null;
  back?: Uint8Array | null;
} = {}): Request {
  const form = new FormData();
  form.append("cnic", new File([opts.cnic ?? "35202-1234567-1"], "cnic.txt"));
  form.append("consent", new File([opts.consent ?? "cnic-consent-2026-11"], "consent.txt"));
  const front = opts.front === undefined ? jpeg({ width: 1600, height: 1010 }) : opts.front;
  const back = opts.back === undefined ? jpeg({ width: 1600, height: 1010 }) : opts.back;
  if (front) form.append("front", new File([new Uint8Array(front)], "front.jpg", { type: "image/jpeg" }));
  if (back) form.append("back", new File([new Uint8Array(back)], "back.jpg", { type: "image/jpeg" }));
  const headers: Record<string, string> = {};
  const token = opts.token === undefined ? "valid-token" : opts.token;
  if (token) headers.Authorization = `Bearer ${token}`;
  return new Request("http://localhost/identity-upload", { method: "POST", headers, body: form });
}

Deno.test("stores both sides without metadata and records the submission", async () => {
  const { deps: d, calls } = deps();
  const res = await handleIdentityUpload(request({ back: png({ width: 1600, height: 1010 }) }), d);

  assertEquals(res.status, 200);
  assertEquals(await res.json(), { status: "cnic_pending", attempt: 1 });
  assertEquals(calls.uploads.map((u) => u.path), [
    `${USER}/5ub00000-0000-0000-0000-000000000001/front.jpg`,
    `${USER}/5ub00000-0000-0000-0000-000000000001/back.png`,
  ]);
  assertEquals(calls.uploads.map((u) => u.contentType), ["image/jpeg", "image/png"]);
  for (const u of calls.uploads) {
    assert(!contains(u.bytes, SECRET_GPS), `${u.path} still has GPS data`);
  }
  assert(!hasMetadata(calls.uploads[0].bytes, "jpeg"));
  assert(!hasMetadata(calls.uploads[1].bytes, "png"));

  const rec = calls.recorded[0];
  assertEquals(rec.last4, "5671");
  assertEquals(rec.consentVersion, "cnic-consent-2026-11");
  assert(/^[0-9a-f]{64}$/.test(rec.hash));
  assert(!JSON.stringify(rec).includes("3520212345671"), "the CNIC number is never passed on");
});

Deno.test("requires a signed-in user", async () => {
  const { deps: d, calls } = deps();
  assertEquals((await handleIdentityUpload(request({ token: null }), d)).status, 401);
  assertEquals((await handleIdentityUpload(request({ token: "forged" }), d)).status, 401);
  assertEquals(calls.uploads.length, 0);
});

Deno.test("checks the CNIC number and consent", async () => {
  const { deps: d, calls } = deps();
  assertEquals((await handleIdentityUpload(request({ cnic: "12345" }), d)).status, 400);
  assertEquals((await handleIdentityUpload(request({ consent: "" }), d)).status, 400);
  assertEquals(calls.uploads.length, 0);
});

Deno.test("accepts only real JPEG or PNG images of a readable size", async () => {
  const { deps: d, calls } = deps();
  const pdf = new TextEncoder().encode("%PDF-1.7" + "x".repeat(20_000));
  assertEquals((await handleIdentityUpload(request({ front: pdf }), d)).status, 415);
  assertEquals((await handleIdentityUpload(request({ front: null }), d)).status, 400);
  assertEquals(
    (await handleIdentityUpload(request({ front: jpeg({ width: 640, height: 400 }) }), d)).status,
    400,
  );
  assertEquals(
    (await handleIdentityUpload(request({ front: jpeg({ width: 1600, height: 1010, scanBytes: 200 }) }), d))
      .status,
    400,
    "files under 10 KB are refused",
  );
  assertEquals(
    (await handleIdentityUpload(
      request({ front: jpeg({ width: 1600, height: 1010, scanBytes: 5_300_000 }) }),
      d,
    ))
      .status,
    413,
    "files over 5 MB are refused",
  );
  assertEquals(calls.uploads.length, 0);
});

Deno.test("stores nothing when the account may not upload", async () => {
  const { deps: d, calls } = deps({
    precheck: () => Promise.reject(new DbError("P0001", "You have used all CNIC upload attempts.")),
  });
  const res = await handleIdentityUpload(request(), d);
  assertEquals(res.status, 422);
  assertEquals((await res.json()).error, "You have used all CNIC upload attempts.");
  assertEquals(calls.uploads.length, 0);
});

Deno.test("removes stored files when recording fails", async () => {
  const { deps: d, calls } = deps({
    record: () => Promise.reject(new DbError("23505", "This CNIC is already registered to another account.")),
  });
  const res = await handleIdentityUpload(request(), d);
  assertEquals(res.status, 409);
  assertEquals(calls.uploads.length, 2);
  assertEquals(calls.removed, [calls.uploads.map((u) => u.path)]);
});

Deno.test("removes the first file when the second upload fails", async () => {
  let n = 0;
  const { deps: d, calls } = deps({
    upload: () => (++n === 2 ? Promise.reject(new Error("storage down")) : Promise.resolve()),
  });
  const res = await handleIdentityUpload(request(), d);
  assertEquals(res.status, 500);
  assertEquals(calls.removed.length, 1);
  assertEquals(calls.removed[0].length, 1);
  assertEquals(calls.recorded.length, 0);
});
