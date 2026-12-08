import Link from "next/link";
import { notFound } from "next/navigation";

import { Badge, Button, Card, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { rejectionReasons } from "@/lib/validation";

import { decide } from "./actions";
import { ImageViewer } from "./image-viewer";

interface Submission {
  submission_id: string;
  full_name: string;
  phone_masked: string;
  account_status: string;
  attempt_no: number;
  cnic_last4: string;
  status: "pending" | "approved" | "rejected";
  submitted_at: string;
  reviewed_at: string | null;
  rejection_reason: string | null;
  rejection_note: string | null;
  files_available: boolean;
  previous_attempts: number;
}

const CHECKLIST = [
  "Both images are clear and unedited",
  "Front and back belong to the same card",
  "Name matches the profile name",
  "The last 4 digits match",
  "The card has not expired",
  "Date of birth meets the minimum age (18)",
];

const REASON_LABELS: Record<(typeof rejectionReasons)[number], string> = {
  blurry: "Not readable (blurry, glare, cut off)",
  mismatch: "Details do not match the profile",
  expired: "CNIC expired",
  duplicate: "CNIC already used by another account",
  underage: "Under the minimum age",
  other: "Other (explain in the note)",
};

export default async function ReviewPage({ params, searchParams }: PageProps<"/review/[id]">) {
  await requireStaff("review");
  const { id } = await params;
  const { error } = await searchParams;
  const supabase = await createClient();
  const { data } = await supabase.rpc("staff_identity_submission", { p_submission_id: id });
  const s = (data as Submission[] | null)?.[0];
  if (!s) notFound();

  const decideThis = decide.bind(null, s.submission_id);
  const pending = s.status === "pending";

  return (
    <>
      <PageHeader title={`CNIC review: ${s.full_name}`}>
        <Link href="/review" className="text-sm underline">Back to queue</Link>
      </PageHeader>
      <Flash error={typeof error === "string" ? error : undefined} />

      <div className="grid gap-6 lg:grid-cols-3">
        <Card className="lg:col-span-2">
          <h2 className="mb-3 font-semibold">Images</h2>
          <ImageViewer submissionId={s.submission_id} available={s.files_available} />
        </Card>

        <Card>
          <h2 className="mb-3 font-semibold">Details</h2>
          <dl className="space-y-2 text-sm">
            <div><dt className="text-slate-500">Name on profile</dt><dd className="font-medium">{s.full_name}</dd></div>
            <div><dt className="text-slate-500">WhatsApp</dt><dd className="font-mono text-xs">{s.phone_masked}</dd></div>
            <div><dt className="text-slate-500">CNIC number ends</dt><dd className="font-mono">…{s.cnic_last4}</dd></div>
            <div><dt className="text-slate-500">Attempt</dt><dd>{s.attempt_no} ({s.previous_attempts} earlier)</dd></div>
            <div><dt className="text-slate-500">Submitted</dt><dd>{formatPkt(s.submitted_at)}</dd></div>
            <div>
              <dt className="text-slate-500">Status</dt>
              <dd>
                <Badge tone={s.status === "approved" ? "green" : s.status === "rejected" ? "red" : "amber"}>{s.status}</Badge>
              </dd>
            </div>
          </dl>
        </Card>
      </div>

      {pending ? (
        <div className="mt-6 grid gap-6 lg:grid-cols-3">
          <Card>
            <h2 className="mb-3 font-semibold">Checklist</h2>
            <ul className="list-disc space-y-1 pl-5 text-sm text-slate-700">
              {CHECKLIST.map((c) => <li key={c}>{c}</li>)}
            </ul>
          </Card>

          <Card>
            <h2 className="mb-3 font-semibold">Approve</h2>
            <form action={decideThis} className="space-y-3">
              <input type="hidden" name="decision" value="approved" />
              <Field label="Date of birth (from the CNIC)">
                <input type="date" name="date_of_birth" required className={inputClass} />
              </Field>
              <Field label="CNIC expiry date">
                <input type="date" name="cnic_expiry" required className={inputClass} />
              </Field>
              <Button type="submit">Approve CNIC</Button>
            </form>
          </Card>

          <Card>
            <h2 className="mb-3 font-semibold">Reject</h2>
            <form action={decideThis} className="space-y-3">
              <input type="hidden" name="decision" value="rejected" />
              <Field label="Reason (shown to the user)">
                <select name="reason" required className={inputClass} defaultValue="">
                  <option value="" disabled>Choose a reason</option>
                  {rejectionReasons.map((r) => <option key={r} value={r}>{REASON_LABELS[r]}</option>)}
                </select>
              </Field>
              <Field label="Note to the user (optional)" hint="Shown in the app. Do not include personal data.">
                <textarea name="note" maxLength={500} rows={3} className={inputClass} />
              </Field>
              <Button type="submit" variant="danger">Reject CNIC</Button>
            </form>
          </Card>
        </div>
      ) : (
        <p className="mt-6 text-sm text-slate-600">
          Decided {s.reviewed_at ? formatPkt(s.reviewed_at) : ""}.
          {s.rejection_reason && ` Reason: ${s.rejection_reason}.`}
        </p>
      )}
    </>
  );
}
