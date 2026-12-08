// Deletes CNIC images whose retention period has ended (default 30 days
// after the review decision; app_config.cnic_retention_days). Called daily by
// pg_cron through pg_net with a shared secret. The decision record, CNIC hash
// and last 4 digits stay; only the images go.
//
// Secrets: CRON_SECRET (same value as the Vault secret "cron_secret").
// SUPABASE_URL and the service role key are provided by the platform.

import { createClient } from "npm:@supabase/supabase-js@2";

interface DueRow {
  id: string;
  front_path: string | null;
  back_path: string | null;
}

function constantTimeEqual(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  }
  return diff === 0;
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET");
  if (!secret || !constantTimeEqual(req.headers.get("x-cron-secret") ?? "", secret)) {
    return json(401, { error: "unauthorised" });
  }

  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  if (!serviceKey || !url) return json(500, { error: "missing platform configuration" });

  const supabase = createClient(url, serviceKey, { auth: { persistSession: false } });

  const { data, error } = await supabase.rpc("identity_files_due");
  if (error) {
    console.error("purge-identity-files: listing failed", error.message);
    return json(500, { error: "listing failed" });
  }

  const rows = (data ?? []) as DueRow[];
  let deleted = 0;
  for (let i = 0; i < rows.length; i += 100) {
    const batch = rows.slice(i, i + 100);
    const paths = batch.flatMap((r) => [r.front_path, r.back_path]).filter((p): p is string => !!p);
    if (paths.length > 0) {
      const { error: removeError } = await supabase.storage.from("identity-documents").remove(paths);
      if (removeError) {
        console.error("purge-identity-files: delete failed", removeError.message);
        return json(500, { error: "delete failed", deleted });
      }
    }
    const { error: markError } = await supabase.rpc("mark_identity_files_deleted", {
      p_ids: batch.map((r) => r.id),
    });
    if (markError) {
      console.error("purge-identity-files: marking failed", markError.message);
      return json(500, { error: "marking failed", deleted });
    }
    deleted += batch.length;
  }

  console.log("purge-identity-files: done", { submissions: deleted });
  return json(200, { deleted });
});
