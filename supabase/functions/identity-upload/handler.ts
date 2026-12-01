// CNIC upload: validates the request, cleans the images and stores them in
// the private identity-documents bucket, then records the submission.
//
// Request: multipart/form-data with the caller's JWT
//   cnic     text  "12345-1234567-1"
//   consent  text  consent text version the user agreed to
//   front    file  JPEG or PNG
//   back     file  JPEG or PNG
// Response: 200 {"status": "cnic_pending", "attempt": n} or {"error": "..."}

import { cnicHash, normalizeCnic } from "./cnic.ts";
import { detectImageType, ImageFormatError, imageSize, type ImageType, stripMetadata } from "./image.ts";

export const MAX_FILE_BYTES = 5 * 1024 * 1024;
export const MIN_FILE_BYTES = 10 * 1024;
const MAX_REQUEST_BYTES = 2 * MAX_FILE_BYTES + 64 * 1024;
// A readable CNIC photo: at least 800 px on the long side, 500 on the short.
const MIN_LONG_SIDE = 800;
const MIN_SHORT_SIDE = 500;

/** Error raised by a database function (code and message as Postgres sent them). */
export class DbError extends Error {
  constructor(readonly code: string, message: string) {
    super(message);
  }
}

export interface UploadDeps {
  hashKey: string;
  getUserId(jwt: string): Promise<string | null>;
  precheck(userId: string, hash: string): Promise<void>;
  upload(path: string, bytes: Uint8Array, contentType: string): Promise<void>;
  remove(paths: string[]): Promise<void>;
  record(args: {
    userId: string;
    submissionId: string;
    hash: string;
    last4: string;
    frontPath: string;
    backPath: string;
    consentVersion: string;
  }): Promise<number>;
  newId(): string;
}

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const fail = (status: number, error: string) => json(status, { error });

function dbErrorResponse(e: DbError): Response {
  switch (e.code) {
    case "P0001":
      return fail(422, e.message);
    case "23505":
      return fail(409, e.message);
    case "P0002":
      return fail(404, e.message);
    default:
      return fail(500, "Something went wrong. Please try again.");
  }
}

async function readText(form: FormData, name: string): Promise<string> {
  const v = form.get(name);
  if (v === null) return "";
  return typeof v === "string" ? v : await v.text();
}

interface CleanImage {
  bytes: Uint8Array;
  type: ImageType;
}

async function readImage(form: FormData, name: "front" | "back"): Promise<CleanImage | Response> {
  const side = name === "front" ? "front" : "back";
  const v = form.get(name);
  if (!(v instanceof File)) return fail(400, `Add a photo of the ${side} of your CNIC.`);
  if (v.size > MAX_FILE_BYTES) return fail(413, `The ${side} photo is larger than 5 MB.`);
  if (v.size < MIN_FILE_BYTES) return fail(400, `The ${side} photo is too small. Take it again.`);

  const raw = new Uint8Array(await v.arrayBuffer());
  const type = detectImageType(raw);
  if (!type) return fail(415, `The ${side} photo must be a JPEG or PNG image.`);
  try {
    const { width, height } = imageSize(raw, type);
    if (Math.max(width, height) < MIN_LONG_SIDE || Math.min(width, height) < MIN_SHORT_SIDE) {
      return fail(400, `The ${side} photo is too small to read. Take it again, closer to the card.`);
    }
    return { bytes: stripMetadata(raw, type), type };
  } catch (e) {
    if (e instanceof ImageFormatError) {
      return fail(400, `The ${side} photo could not be read. Take it again.`);
    }
    throw e;
  }
}

export async function handleIdentityUpload(req: Request, deps: UploadDeps): Promise<Response> {
  if (req.method !== "POST") return fail(405, "Method not allowed");

  const auth = req.headers.get("Authorization") ?? "";
  const jwt = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const userId = jwt ? await deps.getUserId(jwt) : null;
  if (!userId) return fail(401, "Please sign in again.");

  const length = Number(req.headers.get("Content-Length") ?? "0");
  if (length > MAX_REQUEST_BYTES) return fail(413, "The photos are too large.");

  let form: FormData;
  try {
    form = await req.formData();
  } catch (_) {
    return fail(400, "Invalid upload.");
  }

  const cnic = normalizeCnic(await readText(form, "cnic"));
  if (!cnic) return fail(400, "Enter your 13-digit CNIC number, for example 12345-1234567-1.");

  const consent = (await readText(form, "consent")).trim();
  if (!/^[a-z0-9.-]{1,40}$/.test(consent)) return fail(400, "Please agree to the CNIC consent first.");

  const front = await readImage(form, "front");
  if (front instanceof Response) return front;
  const back = await readImage(form, "back");
  if (back instanceof Response) return back;

  const hash = await cnicHash(deps.hashKey, cnic);

  try {
    await deps.precheck(userId, hash);
  } catch (e) {
    if (e instanceof DbError) return dbErrorResponse(e);
    throw e;
  }

  const submissionId = deps.newId();
  const ext = (t: ImageType) => (t === "png" ? "png" : "jpg");
  const frontPath = `${userId}/${submissionId}/front.${ext(front.type)}`;
  const backPath = `${userId}/${submissionId}/back.${ext(back.type)}`;
  const uploaded: string[] = [];

  try {
    for (const [path, img] of [[frontPath, front], [backPath, back]] as const) {
      await deps.upload(path, img.bytes, img.type === "png" ? "image/png" : "image/jpeg");
      uploaded.push(path);
    }
    const attempt = await deps.record({
      userId,
      submissionId,
      hash,
      last4: cnic.slice(-4),
      frontPath,
      backPath,
      consentVersion: consent,
    });
    return json(200, { status: "cnic_pending", attempt });
  } catch (e) {
    // Never leave files behind for a submission that was not recorded.
    if (uploaded.length > 0) await deps.remove(uploaded).catch(() => {});
    if (e instanceof DbError) return dbErrorResponse(e);
    console.error("identity-upload: failed", { error: String(e) });
    return fail(500, "Something went wrong. Please try again.");
  }
}
