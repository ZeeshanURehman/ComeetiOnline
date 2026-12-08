// CNIC image viewer for staff (see handler.ts). Deployed with JWT
// verification on; the handler checks role and MFA itself as well.

import { createClient } from "npm:@supabase/supabase-js@2";
import { aalFromJwt, handleIdentityView } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY") ?? "";
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("ADMIN_ORIGIN") ?? "",
  "Access-Control-Allow-Headers": "authorization, content-type, apikey, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });

  const res = await handleIdentityView(req, {
    getCaller: async (jwt) => {
      const { data } = await admin.auth.getUser(jwt);
      return data.user ? { id: data.user.id, aal: aalFromJwt(jwt) } : null;
    },
    rolesOf: async (userId) => {
      const { data } = await admin.from("staff_roles").select("role").eq("user_id", userId);
      return (data ?? []).map((r: { role: string }) => r.role);
    },
    paths: async (id) => {
      const { data } = await admin.from("identity_submissions")
        .select("front_path, back_path").eq("id", id).maybeSingle();
      return data ? { front: data.front_path, back: data.back_path } : null;
    },
    signedUrl: async (path, ttl) => {
      const { data, error } = await admin.storage.from("identity-documents").createSignedUrl(path, ttl);
      if (error || !data) throw new Error(`signing failed: ${error?.message}`);
      return data.signedUrl;
    },
    logView: async (staffId, submissionId, file, ip) => {
      const { error } = await admin.rpc("record_document_view", {
        p_staff_id: staffId,
        p_submission_id: submissionId,
        p_file: file,
        p_ip: ip,
      });
      if (error) throw new Error(`logging failed: ${error.message}`);
    },
  }).catch((e) => {
    console.error("identity-view: failed", { error: String(e) });
    return new Response(JSON.stringify({ error: "Something went wrong." }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  });

  for (const [k, v] of Object.entries(corsHeaders)) res.headers.set(k, v);
  return res;
});
