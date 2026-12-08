import Link from "next/link";
import { Empty, Flash, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

interface QueueRow {
  submission_id: string;
  full_name: string;
  phone_masked: string;
  attempt_no: number;
  cnic_last4: string;
  submitted_at: string;
}

export default async function ReviewQueuePage({ searchParams }: PageProps<"/review">) {
  await requireStaff("review");
  const { ok, error } = await searchParams;
  const supabase = await createClient();
  const { data, error: loadError } = await supabase.rpc("staff_identity_queue");
  const rows = (data ?? []) as QueueRow[];

  return (
    <>
      <PageHeader title="CNIC review" />
      <Flash ok={typeof ok === "string" ? ok : undefined} error={typeof error === "string" ? error : undefined} />
      {loadError ? (
        <Empty>The queue could not be loaded. Refresh to try again.</Empty>
      ) : rows.length === 0 ? (
        <Empty>No CNICs are waiting for review.</Empty>
      ) : (
        <table className="w-full overflow-hidden rounded-xl border border-slate-200 bg-white text-left text-sm">
          <thead className="bg-slate-100 text-slate-600">
            <tr>
              <th className="px-4 py-3">Name</th>
              <th className="px-4 py-3">WhatsApp</th>
              <th className="px-4 py-3">CNIC ends</th>
              <th className="px-4 py-3">Attempt</th>
              <th className="px-4 py-3">Submitted</th>
              <th className="px-4 py-3"><span className="sr-only">Open</span></th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.submission_id} className="border-t border-slate-100">
                <td className="px-4 py-3 font-medium">{r.full_name}</td>
                <td className="px-4 py-3 font-mono text-xs">{r.phone_masked}</td>
                <td className="px-4 py-3 font-mono">…{r.cnic_last4}</td>
                <td className="px-4 py-3">{r.attempt_no}</td>
                <td className="px-4 py-3">{formatPkt(r.submitted_at)}</td>
                <td className="px-4 py-3 text-right">
                  <Link href={`/review/${r.submission_id}`} className="font-semibold text-[#0E1A35] underline">
                    Review
                  </Link>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
