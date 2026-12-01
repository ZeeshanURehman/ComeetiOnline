"use server";

import { redirect } from "next/navigation";
import { z } from "zod";

import { requireStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { firstError } from "@/lib/validation";

const go = (path: string, kind: "ok" | "error", message: string): never =>
  redirect(`${path}${path.includes("?") ? "&" : "?"}${kind}=${encodeURIComponent(message)}`);

// Notifications ---------------------------------------------------------------

const notificationSchema = z.object({
  type: z.enum(["competition", "result", "account", "verification"]),
  title: z.string().trim().min(1, "Enter a title").max(120),
  body: z.string().trim().min(1, "Enter a message").max(1000),
  link: z.enum(["", "/home", "/my-games", "/results", "/profile"]).default(""),
});

export async function sendNotification(formData: FormData) {
  await requireStaff("notifications");
  const parsed = notificationSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go("/notifications", "error", firstError(parsed.error));
  const n = parsed.data!;
  const supabase = await createClient();
  const { error } = await supabase.rpc("staff_send_notification", {
    p_user_id: null,
    p_type: n.type,
    p_title: n.title,
    p_body: n.body,
    p_link: n.link || null,
  });
  if (error) go("/notifications", "error", error.message);
  go("/notifications", "ok", "Sent to all approved users.");
}

// Support ---------------------------------------------------------------------

export async function replyTicket(ticketId: string, formData: FormData) {
  await requireStaff("support");
  const back = `/support/${ticketId}`;
  const body = String(formData.get("body") ?? "").trim();
  const status = String(formData.get("status") ?? "waiting_on_user");
  if (!["open", "waiting_on_user", "resolved"].includes(status)) go(back, "error", "Choose a status.");
  if (body.length > 4000) go(back, "error", "Reply is too long.");
  const supabase = await createClient();
  const { error } = await supabase.rpc("staff_reply_ticket", { p_ticket_id: ticketId, p_body: body, p_status: status });
  if (error) go(back, "error", error.message);
  go(back, "ok", body ? "Reply sent; the user was notified." : "Status updated.");
}

// Users -----------------------------------------------------------------------

export async function setSuspension(userId: string, suspended: boolean, formData: FormData) {
  await requireStaff("staff");
  const reason = String(formData.get("reason") ?? "").trim();
  if (!reason) go("/users", "error", "Give a reason.");
  const supabase = await createClient();
  const { error } = await supabase.rpc("set_account_suspension", {
    p_user_id: userId,
    p_suspended: suspended,
    p_reason: reason,
  });
  if (error) go("/users", "error", error.message);
  go("/users", "ok", suspended ? "Account suspended; the user was notified." : "Account restored.");
}

// Results ---------------------------------------------------------------------

const resultSchema = z.object({
  participation_id: z.string().uuid("Choose the winning entry"),
  display_name: z
    .string()
    .trim()
    .regex(/^[^0-9@+]{2,40}$/, "Public name: first name and last initial, no numbers"),
  city: z.string().trim().regex(/^[^0-9@+]{2,60}$/, "Enter the city"),
  summary: z.string().trim().max(2000).default(""),
});

export async function publishResult(competitionId: string, formData: FormData) {
  await requireStaff("staff");
  const back = `/competitions/${competitionId}`;
  const parsed = resultSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go(back, "error", firstError(parsed.error));
  const r = parsed.data!;
  const supabase = await createClient();
  const { error } = await supabase.rpc("publish_result", {
    p_competition_id: competitionId,
    p_summary: r.summary,
    p_winners: [{ participation_id: r.participation_id, display_name: r.display_name, city: r.city, position: 1 }],
  });
  if (error) go(back, "error", error.message);
  go(back, "ok", "Demo result published; participants were notified.");
}

// Staff -----------------------------------------------------------------------

export async function setRole(userId: string, role: string, grant: boolean) {
  await requireStaff("staff");
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_set_staff_role", { p_user_id: userId, p_role: role, p_grant: grant });
  if (error) go("/staff", "error", error.message);
  go("/staff", "ok", grant ? "Role granted." : "Role removed.");
}

export async function inviteStaff(formData: FormData) {
  await requireStaff("staff");
  const supabase = await createClient();
  const { data, error } = await supabase.functions.invoke("admin-invite", {
    body: { email: String(formData.get("email") ?? ""), role: String(formData.get("role") ?? "") },
  });
  if (error || !data?.invited) {
    const context = (error as { context?: Response } | null)?.context;
    const body = context ? await context.json().catch(() => null) : null;
    go("/staff", "error", body?.error ?? "The invitation could not be sent.");
  }
  go("/staff", "ok", "Invitation sent. They must set up two-factor sign-in on first login.");
}

// Settings --------------------------------------------------------------------

const settingsSchema = z.object({
  min_app_version: z.string().regex(/^\d+\.\d+\.\d+$/, "Version must look like 1.2.3"),
  maintenance: z.literal("on").optional(),
  terms_version: z.string().trim().min(1).max(40),
  cnic_retention_days: z.coerce.number().int().min(1).max(3650),
  max_cnic_attempts: z.coerce.number().int().min(1).max(10),
});

export async function updateSettings(formData: FormData) {
  await requireStaff("settings");
  const parsed = settingsSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go("/settings", "error", firstError(parsed.error));
  const s = parsed.data!;
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_update_settings", {
    p_min_app_version: s.min_app_version,
    p_maintenance: s.maintenance === "on",
    p_terms_version: s.terms_version,
    p_cnic_retention_days: s.cnic_retention_days,
    p_max_cnic_attempts: s.max_cnic_attempts,
  });
  if (error) go("/settings", "error", error.message);
  go("/settings", "ok", "Settings saved.");
}
