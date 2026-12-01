import "server-only";

import { redirect } from "next/navigation";

import { canUse, type Module, type StaffRole } from "@/lib/access";
import { createClient } from "@/lib/supabase/server";

export interface StaffSession {
  userId: string;
  email: string;
  roles: StaffRole[];
}

/**
 * Data access layer for every staff page: a verified MFA session with at
 * least one staff role, and the role for [module] when given.
 */
export async function requireStaff(module?: Module): Promise<StaffSession> {
  const supabase = await createClient();
  const { data } = await supabase.auth.getClaims();
  const claims = data?.claims;
  if (!claims?.sub) redirect("/login");
  if (claims.aal !== "aal2") redirect("/mfa");

  const { data: roles } = await supabase.rpc("staff_my_roles");
  const staffRoles = (roles ?? []) as StaffRole[];
  if (staffRoles.length === 0) redirect("/no-access");
  if (module && !canUse(staffRoles, module)) redirect("/no-access");

  return { userId: claims.sub, email: String(claims.email ?? ""), roles: staffRoles };
}
