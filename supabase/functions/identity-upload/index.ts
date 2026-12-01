// CNIC upload Edge Function (see handler.ts for the request format).
//
// Secrets: CNIC_HASH_KEY (at least 32 random characters; never change it
// once real submissions exist, or duplicate detection stops working).
// SUPABASE_URL and the service role key are provided by the platform.

import { createClient } from "npm:@supabase/supabase-js@2";
import { DbError, handleIdentityUpload } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY") ?? "";
const hashKey = Deno.env.get("CNIC_HASH_KEY") ?? "";

const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
const bucket = () => admin.storage.from("identity-documents");

function check<T>(result: { data: T; error: { code?: string; message: string } | null }): T {
  if (result.error) throw new DbError(result.error.code ?? "", result.error.message);
  return result.data;
}

Deno.serve((req) => {
  if (!url || !serviceKey || hashKey.length < 32) {
    console.error("identity-upload: missing configuration");
    return new Response(JSON.stringify({ error: "Upload is not available right now." }), {
      status: 503,
      headers: { "Content-Type": "application/json" },
    });
  }
  return handleIdentityUpload(req, {
    hashKey,
    getUserId: async (jwt) => (await admin.auth.getUser(jwt)).data.user?.id ?? null,
    precheck: async (userId, hash) => {
      check(await admin.rpc("identity_submission_precheck", { p_user_id: userId, p_cnic_hash: hash }));
    },
    upload: async (path, bytes, contentType) => {
      const { error } = await bucket().upload(path, bytes, { contentType, upsert: false });
      if (error) throw new Error(`upload failed: ${error.message}`);
    },
    remove: async (paths) => {
      await bucket().remove(paths);
    },
    record: async (a) =>
      check(
        await admin.rpc("record_identity_submission", {
          p_user_id: a.userId,
          p_submission_id: a.submissionId,
          p_cnic_hash: a.hash,
          p_cnic_last4: a.last4,
          p_front_path: a.frontPath,
          p_back_path: a.backPath,
          p_consent_version: a.consentVersion,
        }),
      ) as number,
    newId: () => crypto.randomUUID(),
  });
});
