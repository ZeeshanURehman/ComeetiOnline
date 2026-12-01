"use server";

import { redirect } from "next/navigation";

import { requireStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { firstError, reviewSchema } from "@/lib/validation";

export interface ImageLinks {
  front: string;
  back: string;
  expiresIn: number;
}

/** Opens the CNIC images through identity-view, which logs every view. */
export async function openImages(submissionId: string): Promise<ImageLinks | { error: string }> {
  await requireStaff("review");
  const supabase = await createClient();
  const { data, error } = await supabase.functions.invoke("identity-view", {
    body: { submission_id: submissionId },
  });
  if (error || !data?.front_url) {
    const context = (error as { context?: Response } | null)?.context;
    const body = context ? await context.json().catch(() => null) : null;
    return { error: body?.error ?? "The images could not be opened." };
  }
  return { front: data.front_url, back: data.back_url, expiresIn: data.expires_in };
}

export async function decide(submissionId: string, formData: FormData) {
  await requireStaff("review");
  const back = `/review/${submissionId}`;
  const parsed = reviewSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) redirect(`${back}?error=${encodeURIComponent(firstError(parsed.error))}`);

  const input = parsed.data;
  const supabase = await createClient();
  const { error } = await supabase.rpc(
    "review_identity",
    input.decision === "approved"
      ? {
          p_submission_id: submissionId,
          p_decision: "approved",
          p_date_of_birth: input.date_of_birth,
          p_cnic_expiry: input.cnic_expiry,
        }
      : {
          p_submission_id: submissionId,
          p_decision: "rejected",
          p_reason: input.reason,
          p_note: input.note || null,
        },
  );
  // Our database functions raise plain-language messages for rule failures.
  if (error) redirect(`${back}?error=${encodeURIComponent(error.message)}`);
  redirect(`/review?ok=${encodeURIComponent(input.decision === "approved" ? "CNIC approved." : "CNIC rejected; the user was notified.")}`);
}
