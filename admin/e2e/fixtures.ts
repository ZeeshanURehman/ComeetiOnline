import { createClient } from "@supabase/supabase-js";
import { generate } from "otplib";
import type { Page } from "@playwright/test";
import { expect } from "@playwright/test";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "http://127.0.0.1:54321";
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY ?? "";

/** Test-only admin client (local stack). Never used by the dashboard itself. */
export const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

export const PASSWORD = "e2e-Test-password-123!";

type Role = "support" | "verification_staff" | "editor" | "admin";

/** Creates a confirmed staff account with the given role. */
export async function createStaff(role: Role): Promise<string> {
  const email = `${role}-${Date.now()}-${Math.floor(Math.random() * 1e6)}@e2e.test`;
  const { data, error } = await admin.auth.admin.createUser({ email, password: PASSWORD, email_confirm: true });
  if (error || !data.user) throw error ?? new Error("createUser failed");
  const insert = await admin.from("staff_roles").insert({ user_id: data.user.id, role });
  if (insert.error) throw insert.error;
  return email;
}

/** Signs in and completes TOTP enrolment; returns the TOTP secret. */
export async function signInWithMfa(page: Page, email: string): Promise<string> {
  await page.goto("/login");
  await page.getByLabel("Email").fill(email);
  await page.getByLabel("Password").fill(PASSWORD);
  await page.getByRole("button", { name: "Continue" }).click();
  await expect(page).toHaveURL(/\/mfa$/);

  const keyText = await page.getByText(/Or enter this key:/).textContent();
  const secret = (keyText ?? "").replace("Or enter this key:", "").trim();
  await page.getByLabel("Six-digit code").fill(await generate({ secret }));
  await page.getByRole("button", { name: "Verify" }).click();
  await expect(page.getByRole("heading", { name: "Overview" })).toBeVisible();
  return secret;
}

/** A user who has uploaded a CNIC and waits for review. */
export async function createPendingSubmission(): Promise<{ submissionId: string; name: string }> {
  const suffix = String(Math.floor(Math.random() * 1e7)).padStart(7, "0");
  const phone = `+92300${suffix.slice(0, 7)}`;
  const name = `E2E User ${suffix}`;
  const { data, error } = await admin.auth.admin.createUser({
    phone,
    phone_confirm: true,
    user_metadata: { full_name: name },
  });
  if (error || !data.user) throw error ?? new Error("createUser failed");
  const id = data.user.id;

  await admin.from("profiles").update({ accepted_terms_version: "2026-11" }).eq("id", id);
  await admin.from("profiles").update({ account_status: "cnic_pending" }).eq("id", id);

  const submissionId = crypto.randomUUID();
  // 1x1 PNG placeholders; enough for the viewer to load.
  const png = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==",
    "base64",
  );
  for (const side of ["front", "back"]) {
    const up = await admin.storage
      .from("identity-documents")
      .upload(`${id}/${submissionId}/${side}.png`, png, { contentType: "image/png" });
    if (up.error) throw up.error;
  }
  const insert = await admin.from("identity_submissions").insert({
    id: submissionId,
    user_id: id,
    attempt_no: 1,
    cnic_hash: "e".repeat(48) + suffix.padEnd(16, "0").slice(0, 16).replace(/\D/g, "a"),
    cnic_last4: suffix.slice(-4),
    front_path: `${id}/${submissionId}/front.png`,
    back_path: `${id}/${submissionId}/back.png`,
    consent_version: "cnic-consent-2026-12",
  });
  if (insert.error) throw insert.error;
  return { submissionId, name };
}
