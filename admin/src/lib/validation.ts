// Form validation for the dashboard. The database checks everything again
// (constraints and functions); these give staff clear messages first.
import { z } from "zod";

import { pktInputToIso } from "@/lib/format";

const pktDate = z
  .string()
  .transform((v, ctx) => {
    const iso = pktInputToIso(v);
    if (!iso) {
      ctx.addIssue({ code: "custom", message: "Enter a date and time" });
      return z.NEVER;
    }
    return iso;
  });

export const competitionSchema = z
  .object({
    title: z.string().trim().min(3, "Title needs at least 3 characters").max(120),
    prize_title: z.string().trim().min(2, "Enter the prize").max(120),
    description: z.string().trim().max(5000).default(""),
    prize_value_pkr: z.coerce
      .number({ message: "Enter the prize value in rupees" })
      .int("Whole rupees only")
      .positive("Prize value must be more than 0")
      .max(1_000_000_000),
    opens_at: pktDate,
    closes_at: pktDate,
    featured_rank: z
      .union([z.literal(""), z.coerce.number().int().min(1).max(5)])
      .transform((v) => (v === "" ? null : v)),
    max_participants: z
      .union([z.literal(""), z.coerce.number().int().positive()])
      .transform((v) => (v === "" ? null : v)),
  })
  .refine((c) => new Date(c.closes_at) > new Date(c.opens_at), {
    message: "Closing time must be after opening time",
    path: ["closes_at"],
  });

export type CompetitionInput = z.infer<typeof competitionSchema>;

export const rulesSchema = z.object({
  rules_text: z.string().trim().min(10, "Rules need at least 10 characters").max(20000),
  min_age: z.coerce.number().int().min(18, "Minimum age is 18").max(100),
});

export const rejectionReasons = ["blurry", "mismatch", "expired", "duplicate", "underage", "other"] as const;

export const reviewSchema = z.discriminatedUnion("decision", [
  z.object({
    decision: z.literal("approved"),
    date_of_birth: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Enter the date of birth from the CNIC"),
    cnic_expiry: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Enter the expiry date from the CNIC"),
  }),
  z.object({
    decision: z.literal("rejected"),
    reason: z.enum(rejectionReasons, { message: "Choose a reason" }),
    note: z.string().trim().max(500).optional().default(""),
  }),
]);

export type ReviewInput = z.infer<typeof reviewSchema>;

/** First error message of a failed parse, for a single error line. */
export function firstError(error: z.ZodError): string {
  return error.issues[0]?.message ?? "Check the form";
}

export const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp"];
export const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
