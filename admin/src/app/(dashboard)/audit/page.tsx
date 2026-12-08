import Link from "next/link";

import { Button, Empty, inputClass, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

interface Entry {
  id: number;
  at: string;
  actor_id: string | null;
  actor_role: string;
  action: string;
  entity: string;
  entity_id: string | null;
  before: unknown;
  after: unknown;
  reason: string | null;
  ip: string | null;
}

const PAGE = 100;

/** Read-only view of the append-only audit log (admins only). */
export default async function AuditPage({ searchParams }: PageProps<"/audit">) {
  await requireStaff("audit");
  const sp = await searchParams;
  const action = typeof sp.action === "string" && /^[a-z_]{1,40}$/.test(sp.action) ? sp.action : "";
  const page = Math.max(0, Number(sp.page ?? 0) || 0);
  const supabase = await createClient();
  const { data } = await supabase.rpc("admin_audit_log", {
    p_action: action || null,
    p_limit: PAGE,
    p_offset: page * PAGE,
  });
  const rows = (data ?? []) as Entry[];

  return (
    <>
      <PageHeader title="Audit log" />
      <p className="mb-4 text-sm text-slate-600">Every staff action and every CNIC image view. Entries cannot be edited or deleted.</p>
      <form className="mb-4 flex gap-2" role="search">
        <input name="action" defaultValue={action} placeholder="Action, e.g. review_identity" aria-label="Action" className={`${inputClass} max-w-xs`} />
        <Button type="submit" variant="secondary">Filter</Button>
      </form>
      {rows.length === 0 ? (
        <Empty>No entries.</Empty>
      ) : (
        <table className="w-full rounded-xl border border-slate-200 bg-white text-left text-xs">
          <thead className="bg-slate-100 text-slate-600">
            <tr>
              <th className="px-3 py-2">When</th>
              <th className="px-3 py-2">Who</th>
              <th className="px-3 py-2">Action</th>
              <th className="px-3 py-2">Record</th>
              <th className="px-3 py-2">Details</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.id} className="border-t border-slate-100 align-top">
                <td className="px-3 py-2 whitespace-nowrap">{formatPkt(r.at)}</td>
                <td className="px-3 py-2">
                  {r.actor_role}
                  <br />
                  <span className="font-mono text-slate-500">{r.actor_id?.slice(0, 8) ?? "system"}</span>
                  {r.ip && <><br /><span className="text-slate-500">{r.ip}</span></>}
                </td>
                <td className="px-3 py-2 font-mono">{r.action}</td>
                <td className="px-3 py-2">{r.entity}<br /><span className="font-mono text-slate-500">{r.entity_id?.slice(0, 8)}</span></td>
                <td className="px-3 py-2">
                  {r.reason && <p className="mb-1">Reason: {r.reason}</p>}
                  {(r.before != null || r.after != null) && (
                    <details>
                      <summary className="cursor-pointer text-slate-600">Show</summary>
                      <pre className="mt-1 max-w-md overflow-auto whitespace-pre-wrap text-[11px]">
                        {JSON.stringify({ before: r.before, after: r.after }, null, 2)}
                      </pre>
                    </details>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
      <div className="mt-4 flex gap-4 text-sm">
        {page > 0 && <Link className="underline" href={`/audit?action=${action}&page=${page - 1}`}>Newer</Link>}
        {rows.length === PAGE && <Link className="underline" href={`/audit?action=${action}&page=${page + 1}`}>Older</Link>}
      </div>
    </>
  );
}
