import { Badge, Button, Empty, Flash, inputClass, PageHeader } from "@/components/ui";
import { canUse } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

import { setSuspension } from "../admin-actions";

const STATUSES = [
  "incomplete", "otp_pending", "otp_verified", "cnic_pending",
  "cnic_verified", "cnic_rejected", "approved", "suspended",
] as const;

interface UserRow {
  id: string;
  full_name: string;
  phone_masked: string;
  account_status: (typeof STATUSES)[number];
  created_at: string;
  approved_at: string | null;
  suspended_reason: string | null;
}

const tone = (s: string) =>
  s === "approved" ? "green" : s === "suspended" || s === "cnic_rejected" ? "red" : s === "cnic_pending" ? "amber" : "slate";

export default async function UsersPage({ searchParams }: PageProps<"/users">) {
  const staff = await requireStaff("users");
  const isAdmin = canUse(staff.roles, "staff");
  const sp = await searchParams;
  const q = typeof sp.q === "string" ? sp.q : "";
  const status = typeof sp.status === "string" && (STATUSES as readonly string[]).includes(sp.status) ? sp.status : "";

  const supabase = await createClient();
  const { data } = await supabase.rpc("staff_list_users", {
    p_search: q || null,
    p_status: status || null,
    p_limit: 100,
  });
  const rows = (data ?? []) as UserRow[];

  return (
    <>
      <PageHeader title="Users" />
      <Flash ok={typeof sp.ok === "string" ? sp.ok : undefined} error={typeof sp.error === "string" ? sp.error : undefined} />
      <form className="mb-4 flex flex-wrap gap-2" role="search">
        <input name="q" defaultValue={q} placeholder="Name or last 4 digits" aria-label="Search" className={`${inputClass} max-w-xs`} />
        <select name="status" defaultValue={status} aria-label="Account status" className={`${inputClass} max-w-48`}>
          <option value="">All statuses</option>
          {STATUSES.map((s) => <option key={s} value={s}>{s.replace(/_/g, " ")}</option>)}
        </select>
        <Button type="submit" variant="secondary">Search</Button>
      </form>
      <p className="mb-3 text-xs text-slate-500">Phone numbers are masked. Showing up to 100 results.</p>
      {rows.length === 0 ? (
        <Empty>No users match.</Empty>
      ) : (
        <table className="w-full rounded-xl border border-slate-200 bg-white text-left text-sm">
          <thead className="bg-slate-100 text-slate-600">
            <tr>
              <th className="px-4 py-3">Name</th>
              <th className="px-4 py-3">WhatsApp</th>
              <th className="px-4 py-3">Status</th>
              <th className="px-4 py-3">Joined</th>
              {isAdmin && <th className="px-4 py-3">Account</th>}
            </tr>
          </thead>
          <tbody>
            {rows.map((u) => (
              <tr key={u.id} className="border-t border-slate-100">
                <td className="px-4 py-3 font-medium">{u.full_name || <span className="text-slate-400">No name yet</span>}</td>
                <td className="px-4 py-3 font-mono text-xs">{u.phone_masked}</td>
                <td className="px-4 py-3">
                  <Badge tone={tone(u.account_status)}>{u.account_status.replace(/_/g, " ")}</Badge>
                  {u.suspended_reason && <span className="ml-2 text-xs text-slate-500">{u.suspended_reason}</span>}
                </td>
                <td className="px-4 py-3">{formatPkt(u.created_at)}</td>
                {isAdmin && (
                  <td className="px-4 py-3">
                    <details>
                      <summary className="cursor-pointer text-xs underline">
                        {u.account_status === "suspended" ? "Restore" : "Suspend"}
                      </summary>
                      <form action={setSuspension.bind(null, u.id, u.account_status !== "suspended")} className="mt-2 flex gap-2">
                        <input name="reason" required placeholder="Reason (audited)" aria-label="Reason" className={`${inputClass} w-44`} />
                        <Button type="submit" variant={u.account_status === "suspended" ? "secondary" : "danger"}>
                          Confirm
                        </Button>
                      </form>
                    </details>
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </>
  );
}
