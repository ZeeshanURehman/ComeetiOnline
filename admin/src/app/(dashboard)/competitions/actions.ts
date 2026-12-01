"use server";

import { randomUUID } from "node:crypto";
import { redirect } from "next/navigation";

import { requireStaff } from "@/lib/auth";
import type { CompetitionStatus } from "@/lib/competitions";
import { createClient } from "@/lib/supabase/server";
import { competitionSchema, firstError, IMAGE_TYPES, MAX_IMAGE_BYTES, rulesSchema } from "@/lib/validation";

const go = (path: string, kind: "ok" | "error", message: string): never =>
  redirect(`${path}?${kind}=${encodeURIComponent(message)}`);

export async function createCompetition(formData: FormData) {
  await requireStaff("competitions");
  const parsed = competitionSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go("/competitions/new", "error", firstError(parsed.error));

  const supabase = await createClient();
  const { data, error } = await supabase.from("competitions").insert(parsed.data!).select("id").single();
  if (error || !data) go("/competitions/new", "error", error?.message ?? "Could not create the competition");
  go(`/competitions/${data!.id}`, "ok", "Draft created. Add images and rules, then schedule it.");
}

export async function updateCompetition(id: string, formData: FormData) {
  await requireStaff("competitions");
  const back = `/competitions/${id}`;
  const parsed = competitionSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go(back, "error", firstError(parsed.error));

  const supabase = await createClient();
  const { error } = await supabase.from("competitions").update(parsed.data!).eq("id", id);
  if (error) go(back, "error", error.message);
  go(back, "ok", "Saved.");
}

export async function setStatus(id: string, status: CompetitionStatus) {
  await requireStaff("competitions");
  const supabase = await createClient();
  const { error } = await supabase.rpc("set_competition_status", { p_competition_id: id, p_status: status });
  if (error) go(`/competitions/${id}`, "error", error.message);
  go(`/competitions/${id}`, "ok", `Status changed to ${status.replace(/_/g, " ")}.`);
}

export async function deleteDraft(id: string) {
  await requireStaff("competitions");
  const supabase = await createClient();
  const { error, count } = await supabase.from("competitions").delete({ count: "exact" }).eq("id", id).eq("status", "draft");
  if (error || !count) go(`/competitions/${id}`, "error", "Only drafts without published rules can be deleted.");
  go("/competitions", "ok", "Draft deleted.");
}

export async function uploadImage(id: string, formData: FormData) {
  await requireStaff("competitions");
  const back = `/competitions/${id}`;
  const file = formData.get("image");
  const alt = String(formData.get("alt_text") ?? "").trim();
  if (!(file instanceof File) || file.size === 0) go(back, "error", "Choose an image.");
  const image = file as File;
  if (!IMAGE_TYPES.includes(image.type)) go(back, "error", "Use a JPEG, PNG or WebP image.");
  if (image.size > MAX_IMAGE_BYTES) go(back, "error", "Images must be 5 MB or smaller.");
  if (alt.length < 3) go(back, "error", "Describe the image for screen readers (at least 3 characters).");

  const supabase = await createClient();
  const ext = image.type === "image/png" ? "png" : image.type === "image/webp" ? "webp" : "jpg";
  const path = `competitions/${id}/${randomUUID()}.${ext}`;
  const upload = await supabase.storage.from("prize-images").upload(path, image, { contentType: image.type });
  if (upload.error) go(back, "error", "Upload failed. Try again.");

  const { count } = await supabase.from("competition_images").select("id", { count: "exact", head: true }).eq("competition_id", id);
  const { error } = await supabase.from("competition_images").insert({
    competition_id: id,
    path,
    alt_text: alt,
    sort_order: count ?? 0,
  });
  if (error) {
    await supabase.storage.from("prize-images").remove([path]);
    go(back, "error", error.message);
  }
  go(back, "ok", "Image added.");
}

export async function removeImage(id: string, imageId: string, path: string) {
  await requireStaff("competitions");
  const supabase = await createClient();
  const { error } = await supabase.from("competition_images").delete().eq("id", imageId).eq("competition_id", id);
  if (error) go(`/competitions/${id}`, "error", error.message);
  await supabase.storage.from("prize-images").remove([path]);
  go(`/competitions/${id}`, "ok", "Image removed.");
}

export async function addRules(id: string, formData: FormData) {
  await requireStaff("competitions");
  const back = `/competitions/${id}`;
  const parsed = rulesSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) go(back, "error", firstError(parsed.error));

  const supabase = await createClient();
  const { data: latest } = await supabase
    .from("competition_rules")
    .select("version")
    .eq("competition_id", id)
    .order("version", { ascending: false })
    .limit(1)
    .maybeSingle();
  const { error } = await supabase.from("competition_rules").insert({
    competition_id: id,
    version: (latest?.version ?? 0) + 1,
    rules_text: parsed.data!.rules_text,
    eligibility: { min_age: parsed.data!.min_age, verification_required: true },
  });
  if (error) go(back, "error", error.message);
  go(back, "ok", "Rules version saved as a draft. Publish it to use it.");
}

/** Publishes a rules version and makes it the competition's current rules. */
export async function publishRules(id: string, rulesId: string) {
  await requireStaff("competitions");
  const back = `/competitions/${id}`;
  const supabase = await createClient();
  const published = await supabase
    .from("competition_rules")
    .update({ published_at: new Date().toISOString() })
    .eq("id", rulesId)
    .eq("competition_id", id)
    .is("published_at", null);
  if (published.error) go(back, "error", published.error.message);
  const { error } = await supabase.from("competitions").update({ rules_id: rulesId }).eq("id", id);
  if (error) go(back, "error", error.message);
  go(back, "ok", "Rules published. Published rules cannot be changed; add a new version instead.");
}
