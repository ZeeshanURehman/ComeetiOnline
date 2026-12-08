import Link from "next/link";

import { Badge, Empty, Flash, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

interface Ticket {
  ticket_id: string;
  subject: string;
  status: "open" | "waiting_on_user" | "resolved";
  full_name: string;
  phone_masked: string;
  account_status: string;
  last_message_at: string | null;
  created_at: string;
  messages: number;
}

const STATUS = { open: "Open", waiting_on_user: "Waiting for user", resolved: "Resolved" } as const;

export default async function SupportInboxPage({ searchParams }: PageProps<"/support">) {
  await requireStaff("support");
  const sp = await searchParams;
  const status = typeof sp.status === "string" && sp.status in STATUS ? sp.status : "";
  const supabase = await createClient();
  const { data } = await supabase.rpc("staff_support_inbox", { p_status: status || null });
  const tickets = (data ?? []) as Ticket[];

  return (
    <>
      <PageHeader title="Support inbox" />
      <Flash ok={typeof sp.ok === "string" ? sp.ok : undefined} error={typeof sp.error === "string" ? sp.error : undefined} />
      <nav className="mb-4 flex gap-3 text-sm" aria-label="Filter">
        {[["", "All"], ...Object.entries(STATUS)].map(([value, label]) => (
          <Link key={value} href={value ? `/support?status=${value}` : "/support"}
            className={status === value ? "font-semibold underline" : "text-slate-600"}>
            {label}
          </Link>
        ))}
      </nav>
      {tickets.length === 0 ? (
        <Empty>No requests.</Empty>
      ) : (
        <table className="w-full rounded-xl border border-slate-200 bg-white text-left text-sm">
          <thead className="bg-slate-100 text-slate-600">
            <tr>
              <th className="px-4 py-3">Subject</th>
              <th className="px-4 py-3">User</th>
              <th className="px-4 py-3">Status</th>
              <th className="px-4 py-3">Last message</th>
            </tr>
          </thead>
          <tbody>
            {tickets.map((t) => (
              <tr key={t.ticket_id} className="border-t border-slate-100">
                <td className="px-4 py-3">
                  <Link href={`/support/${t.ticket_id}`} className="font-medium text-[#0E1A35] underline">{t.subject}</Link>
                  <span className="ml-2 text-xs text-slate-500">{t.messages} messages</span>
                </td>
                <td className="px-4 py-3">{t.full_name}<br /><span className="font-mono text-xs text-slate-500">{t.phone_masked}</span></td>
                <td className="px-4 py-3">
                  <Badge tone={t.status === "open" ? "amber" : t.status === "resolved" ? "green" : "slate"}>{STATUS[t.status]}</Badge>
                </td>
                <td className="px-4 py-3">{formatPkt(t.last_message_at ?? t.created_at)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
