// Staff invitations (see handler.ts). Secret: ADMIN_URL, the dashboard's
// address (for the invitation link).

import { createClient } from "npm:@supabase/supabase-js@2";
import { aalFromJwt } from "../identity-view/handler.ts";
import { handleInvite } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? Deno.env.get("SUPABASE_SECRET_KEY") ?? "";
const adminUrl = Deno.env.get("ADMIN_URL") ?? "";
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

Deno.serve((req) =>
  handleInvite(req, {
    getCaller: async (jwt) => {
      const { data } = await admin.auth.getUser(jwt);
      return data.user ? { id: data.user.id, aal: aalFromJwt(jwt) } : null;
    },
    rolesOf: async (userId) => {
      const { data } = await admin.from("staff_roles").select("role").eq("user_id", userId);
      return (data ?? []).map((r: { role: string }) => r.role);
    },
    invite: async (email) => {
      const { data, error } = await admin.auth.admin.inviteUserByEmail(email, {
        redirectTo: adminUrl ? `${adminUrl}/login` : undefined,
      });
      if (error || !data.user) {
        return { error: "This email already has an account, or the invitation could not be sent." };
      }
      return { userId: data.user.id };
    },
    grantRole: async (userId, role, grantedBy) => {
      const { error } = await admin.from("staff_roles").insert({
        user_id: userId,
        role,
        granted_by: grantedBy,
      });
      if (error) throw new Error(`grant failed: ${error.message}`);
    },
    audit: async (actorId, email, role) => {
      await admin.from("audit_log").insert({
        actor_id: actorId,
        actor_role: "admin",
        action: "invite_staff",
        entity: "staff",
        after: { email, role },
      });
    },
  }).catch((e) => {
    console.error("admin-invite: failed", { error: String(e) });
    return new Response(JSON.stringify({ error: "Something went wrong." }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  })
);
