import Link from "next/link";
import { MODULE_LABELS, MODULE_PATHS, modulesFor } from "@/lib/access";
import { requireStaff } from "@/lib/auth";

import { signOut } from "../login/actions";

export default async function DashboardLayout({ children }: LayoutProps<"/">) {
  const staff = await requireStaff();
  const modules = modulesFor(staff.roles);
  return (
    <div className="flex min-h-screen">
      <aside className="w-56 shrink-0 bg-[#0E1A35] p-4 text-slate-100">
        <p className="mb-1 text-lg font-semibold">ComeetiOnline</p>
        <p className="mb-6 inline-block rounded bg-amber-400 px-2 py-0.5 text-xs font-bold text-[#0E1A35]">
          DEMO DATA ONLY
        </p>
        <nav aria-label="Main">
          <ul className="space-y-1">
            {modules.map((m) => (
              <li key={m}>
                <Link href={MODULE_PATHS[m]} className="block rounded-md px-3 py-2 text-sm hover:bg-white/10">
                  {MODULE_LABELS[m]}
                </Link>
              </li>
            ))}
          </ul>
        </nav>
        <div className="mt-8 border-t border-white/10 pt-4 text-xs text-slate-300">
          <p className="truncate" title={staff.email}>{staff.email}</p>
          <p className="mb-3">{staff.roles.join(", ").replace(/_/g, " ")}</p>
          <form action={signOut}>
            <button className="underline">Sign out</button>
          </form>
        </div>
      </aside>
      <main className="flex-1 p-8">{children}</main>
    </div>
  );
}
