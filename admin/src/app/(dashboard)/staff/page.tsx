import { Badge, Button, Card, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import type { StaffRole } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

import { inviteStaff, setRole } from "../admin-actions";

interface StaffRow {
  user_id: string;
  email: string;
  roles: StaffRole[];
  last_sign_in_at: string | null;
  mfa_enrolled: boolean;
}

const ROLES: { role: StaffRole; label: string }[] = [
  { role: "support", label: "Support" },
  { role: "verification_staff", label: "Verification" },
  { role: "editor", label: "Editor" },
  { role: "admin", label: "Admin" },
];

export default async function StaffPage({ searchParams }: PageProps<"/staff">) {
  const me = await requireStaff("staff");
  const sp = await searchParams;
  const supabase = await createClient();
  const { data } = await supabase.rpc("admin_list_staff");
  const staff = (data ?? []) as StaffRow[];

  return (
    <>
      <PageHeader title="Staff" />
      <Flash ok={typeof sp.ok === "string" ? sp.ok : undefined} error={typeof sp.error === "string" ? sp.error : undefined} />
      <Card className="mb-6">
        <h2 className="mb-3 font-semibold">Invite</h2>
        <form action={inviteStaff} className="flex flex-wrap items-end gap-3">
          <Field label="Work email">
            <input name="email" type="email" required className={`${inputClass} w-72`} />
          </Field>
          <Field label="Role">
            <select name="role" className={inputClass} defaultValue="support">
              {ROLES.map((r) => <option key={r.role} value={r.role}>{r.label}</option>)}
            </select>
          </Field>
          <Button type="submit">Send invitation</Button>
        </form>
        <p className="mt-2 text-xs text-slate-500">
          Give each person only the roles they need. Staff accounts are separate from app accounts.
        </p>
      </Card>
      <table className="w-full rounded-xl border border-slate-200 bg-white text-left text-sm">
        <thead className="bg-slate-100 text-slate-600">
          <tr>
            <th className="px-4 py-3">Email</th>
            <th className="px-4 py-3">Two-factor</th>
            <th className="px-4 py-3">Last sign-in</th>
            <th className="px-4 py-3">Roles</th>
          </tr>
        </thead>
        <tbody>
          {staff.map((s) => (
            <tr key={s.user_id} className="border-t border-slate-100">
              <td className="px-4 py-3">{s.email}{s.user_id === me.userId && <span className="ml-2 text-xs text-slate-500">(you)</span>}</td>
              <td className="px-4 py-3">{s.mfa_enrolled ? <Badge tone="green">Set up</Badge> : <Badge tone="amber">Not yet</Badge>}</td>
              <td className="px-4 py-3">{s.last_sign_in_at ? formatPkt(s.last_sign_in_at) : "Never"}</td>
              <td className="px-4 py-3">
                <div className="flex flex-wrap gap-2">
                  {ROLES.map(({ role, label }) => {
                    const has = s.roles.includes(role);
                    return (
                      <form key={role} action={setRole.bind(null, s.user_id, role, !has)}>
                        <button
                          disabled={s.user_id === me.userId}
                          aria-pressed={has}
                          className={`rounded-md border px-2 py-1 text-xs ${has ? "border-[#0E1A35] bg-[#0E1A35] text-white" : "border-slate-300 text-slate-600"} disabled:opacity-50`}
                          title={has ? `Remove ${label}` : `Grant ${label}`}
                        >
                          {label}
                        </button>
                      </form>
                    );
                  })}
                </div>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </>
  );
}
