import Link from "next/link";
import { Badge, DemoBadge, Empty, Flash, LinkButton, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { type Competition, STATUS_LABELS } from "@/lib/competitions";
import { formatPkr, formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

export default async function CompetitionsPage({ searchParams }: PageProps<"/competitions">) {
  await requireStaff("competitions");
  const { ok, error } = await searchParams;
  const supabase = await createClient();
  const { data } = await supabase
    .from("competitions")
    .select("id, title, prize_title, prize_value_pkr, opens_at, closes_at, status, featured_rank, is_demo")
    .order("opens_at", { ascending: false });
  const rows = (data ?? []) as Competition[];

  return (
    <>
      <PageHeader title="Competitions">
        <LinkButton href="/competitions/new" variant="primary">New competition</LinkButton>
      </PageHeader>
      <Flash ok={typeof ok === "string" ? ok : undefined} error={typeof error === "string" ? error : undefined} />
      {rows.length === 0 ? (
        <Empty>No competitions yet.</Empty>
      ) : (
        <table className="w-full rounded-xl border border-slate-200 bg-white text-left text-sm">
          <thead className="bg-slate-100 text-slate-600">
            <tr>
              <th className="px-4 py-3">Title</th>
              <th className="px-4 py-3">Prize</th>
              <th className="px-4 py-3">Opens</th>
              <th className="px-4 py-3">Closes</th>
              <th className="px-4 py-3">Status</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((c) => (
              <tr key={c.id} className="border-t border-slate-100">
                <td className="px-4 py-3">
                  <Link href={`/competitions/${c.id}`} className="font-medium text-[#0E1A35] underline">{c.title}</Link>{" "}
                  {c.is_demo && <DemoBadge />}
                  {c.featured_rank && <span className="ml-1"><Badge tone="blue">Featured {c.featured_rank}</Badge></span>}
                </td>
                <td className="px-4 py-3">{c.prize_title}<br /><span className="text-xs text-slate-500">{formatPkr(c.prize_value_pkr)}</span></td>
                <td className="px-4 py-3">{formatPkt(c.opens_at)}</td>
                <td className="px-4 py-3">{formatPkt(c.closes_at)}</td>
                <td className="px-4 py-3"><Badge>{STATUS_LABELS[c.status]}</Badge></td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
