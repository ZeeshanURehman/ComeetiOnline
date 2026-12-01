import Link from "next/link";
import { Card, PageHeader } from "@/components/ui";
import { canUse } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";

export default async function OverviewPage() {
  const staff = await requireStaff("overview");
  const supabase = await createClient();

  const tiles: { label: string; value: string | number; href: string }[] = [];
  if (canUse(staff.roles, "review")) {
    const { data } = await supabase.rpc("staff_identity_queue");
    tiles.push({ label: "CNICs waiting for review", value: data?.length ?? "–", href: "/review" });
  }
  if (canUse(staff.roles, "competitions")) {
    const { count } = await supabase
      .from("competitions")
      .select("id", { count: "exact", head: true })
      .in("status", ["scheduled", "open"]);
    tiles.push({ label: "Scheduled or open competitions", value: count ?? "–", href: "/competitions" });
  }

  return (
    <>
      <PageHeader title="Overview" />
      <p className="mb-6 max-w-2xl text-sm text-slate-600">
        Everything in this dashboard is demonstration data. There are no real prizes, no money is collected, and
        nothing selects winners automatically.
      </p>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {tiles.map((t) => (
          <Link key={t.label} href={t.href}>
            <Card className="hover:border-slate-400">
              <p className="text-3xl font-semibold text-[#0E1A35]">{t.value}</p>
              <p className="mt-1 text-sm text-slate-600">{t.label}</p>
            </Card>
          </Link>
        ))}
      </div>
    </>
  );
}
