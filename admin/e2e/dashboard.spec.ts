import { expect, test } from "@playwright/test";

import { admin, createPendingSubmission, createStaff, PASSWORD, signInWithMfa } from "./fixtures";

test("staff pages need two-factor verification", async ({ page }) => {
  const email = await createStaff("verification_staff");
  await page.goto("/review");
  await expect(page).toHaveURL(/\/login$/);

  await page.getByLabel("Email").fill(email);
  await page.getByLabel("Password").fill(PASSWORD);
  await page.getByRole("button", { name: "Continue" }).click();
  await expect(page).toHaveURL(/\/mfa$/);

  // Signed in with a password only (aal1): every staff page sends back to /mfa.
  await page.goto("/review");
  await expect(page).toHaveURL(/\/mfa$/);
});

test("wrong password shows one generic message", async ({ page }) => {
  await page.goto("/login");
  await page.getByLabel("Email").fill("nobody@e2e.test");
  await page.getByLabel("Password").fill("wrong-password");
  await page.getByRole("button", { name: "Continue" }).click();
  await expect(page.getByRole("alert").filter({ hasText: "Email or password is incorrect." })).toBeVisible();
});

test("verification staff review a CNIC; every image view is logged", async ({ page }) => {
  const { submissionId, name } = await createPendingSubmission();
  const email = await createStaff("verification_staff");
  await signInWithMfa(page, email);

  await expect(page.getByRole("link", { name: "Competitions" })).toHaveCount(0);
  await page.getByRole("link", { name: "CNIC review" }).click();
  await page.getByRole("row", { name: new RegExp(name) }).getByRole("link", { name: "Review" }).click();
  await expect(page.getByRole("heading", { name: `CNIC review: ${name}` })).toBeVisible();

  await page.getByRole("button", { name: "Open CNIC images (logged)" }).click();
  await expect(page.getByAltText("CNIC front")).toBeVisible();
  const { count } = await admin
    .from("document_access_log")
    .select("id", { count: "exact", head: true })
    .eq("submission_id", submissionId);
  expect(count).toBe(2);

  await page.getByLabel("Reason (shown to the user)").selectOption("blurry");
  await page.getByRole("button", { name: "Reject CNIC" }).click();
  await expect(page.getByRole("status")).toContainText("CNIC rejected");

  const { data } = await admin.from("audit_log").select("action").eq("entity_id", submissionId);
  expect(data?.map((r) => r.action)).toEqual(expect.arrayContaining(["view_identity_document", "review_identity"]));
});

test("editors manage competitions but cannot open CNIC review", async ({ page }) => {
  const email = await createStaff("editor");
  await signInWithMfa(page, email);

  await expect(page.getByRole("link", { name: "CNIC review" })).toHaveCount(0);
  await page.goto("/review");
  await expect(page).toHaveURL(/\/no-access$/);

  await page.goto("/competitions/new");
  await page.getByLabel("Title").fill("E2E Demo Competition");
  await page.getByLabel("Prize", { exact: true }).fill("Demo Headphones");
  await page.getByLabel("Prize value (PKR)").fill("25000");
  await page.getByLabel("Opens (Pakistan time)").fill("2030-01-01T09:00");
  await page.getByLabel("Closes (Pakistan time)").fill("2030-01-10T21:00");
  await page.getByRole("button", { name: "Create draft" }).click();

  await expect(page.getByRole("status")).toContainText("Draft created");
  await expect(page.getByText("Demo", { exact: true }).first()).toBeVisible();

  // Scheduling needs published rules first.
  await page.getByRole("button", { name: "Schedule" }).click();
  await expect(page.getByRole("alert").filter({ hasText: "Publish the competition rules first" })).toBeVisible();

  await page.getByRole("button", { name: "Save rules draft" }).click();
  await page.getByRole("button", { name: "Publish this version" }).click();
  await page.getByRole("button", { name: "Schedule" }).click();
  await expect(page.getByRole("status")).toContainText("Status changed to scheduled");
});

test("support staff see users with masked numbers only", async ({ page }) => {
  const { name } = await createPendingSubmission();
  const email = await createStaff("support");
  await signInWithMfa(page, email);

  await page.getByRole("link", { name: "Users" }).click();
  await page.getByLabel("Search").fill(name);
  await page.getByRole("button", { name: "Search" }).click();
  const row = page.getByRole("row", { name: new RegExp(name) });
  await expect(row).toContainText("+92 3** ***");
});

test("admins send a notification, see it in the audit log, and cannot switch off demo mode", async ({ page }) => {
  const email = await createStaff("admin");
  await signInWithMfa(page, email);

  await page.getByRole("link", { name: "Notifications" }).click();
  await page.getByLabel("Title").fill("E2E broadcast");
  await page.getByLabel("Message").fill("Demo announcement.");
  await page.getByRole("button", { name: "Send" }).click();
  await expect(page.getByRole("status")).toContainText("Sent to all approved users");

  await page.getByRole("link", { name: "Audit log" }).click();
  await page.getByLabel("Action").fill("send_notification");
  await page.getByRole("button", { name: "Filter" }).click();
  await expect(page.getByRole("cell", { name: "send_notification" }).first()).toBeVisible();

  await page.getByRole("link", { name: "Settings" }).click();
  await expect(page.getByText("cannot be switched off here")).toBeVisible();
});

test("support staff cannot open admin pages", async ({ page }) => {
  const email = await createStaff("support");
  await signInWithMfa(page, email);
  for (const path of ["/audit", "/staff", "/settings", "/competitions"]) {
    await page.goto(path);
    await expect(page).toHaveURL(/\/no-access$/);
  }
});
