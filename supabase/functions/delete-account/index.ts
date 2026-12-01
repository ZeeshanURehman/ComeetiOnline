// Account deletion (see handler.ts).

import { createClient } from "npm:@supabase/supabase-js@2";
import { handleDeleteAccount, lastOtpFromJwt } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY") ?? "";
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

/** All file paths under "<userId>/" in a bucket (one folder level deep). */
async function listUnder(bucket: string, userId: string): Promise<string[]> {
  const out: string[] = [];
  const { data } = await admin.storage.from(bucket).list(userId, { limit: 1000 });
  for (const entry of data ?? []) {
    if (entry.id) {
      out.push(`${userId}/${entry.name}`);
    } else {
      const sub = await admin.storage.from(bucket).list(`${userId}/${entry.name}`, { limit: 1000 });
      for (const f of sub.data ?? []) out.push(`${userId}/${entry.name}/${f.name}`);
    }
  }
  return out;
}

Deno.serve((req) =>
  handleDeleteAccount(req, {
    getCaller: async (jwt) => {
      const { data } = await admin.auth.getUser(jwt);
      return data.user ? { id: data.user.id, lastOtpAt: lastOtpFromJwt(jwt) } : null;
    },
    isStaff: async (userId) => {
      const { count } = await admin.from("staff_roles").select("role", { count: "exact", head: true }).eq(
        "user_id",
        userId,
      );
      return (count ?? 0) > 0;
    },
    listFiles: (bucket, userId) => listUnder(bucket, userId),
    removeFiles: async (bucket, paths) => {
      const { error } = await admin.storage.from(bucket).remove(paths);
      if (error) throw new Error(`remove failed: ${error.message}`);
    },
    recordDeletion: async (userId) => {
      const { error } = await admin.rpc("record_account_deletion", { p_user_id: userId });
      if (error) throw new Error(`audit failed: ${error.message}`);
    },
    deleteUser: async (userId) => {
      const { error } = await admin.auth.admin.deleteUser(userId);
      if (error) throw new Error(`delete failed: ${error.message}`);
    },
    now: () => Math.floor(Date.now() / 1000),
  }).catch((e) => {
    console.error("delete-account: failed", { error: String(e) });
    return new Response(JSON.stringify({ error: "Something went wrong. Please try again." }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  })
);
