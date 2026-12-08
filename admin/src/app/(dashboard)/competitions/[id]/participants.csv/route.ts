import { NextResponse } from "next/server";

import { canUse, type StaffRole } from "@/lib/access";
import { createClient } from "@/lib/supabase/server";

interface Row {
  reference: string;
  public_name: string;
  phone_masked: string;
  participation_status: string;
  account_status: string;
  joined_at: string;
}

const cell = (v: string) => `"${v.replace(/"/g, '""').replace(/^[=+\-@]/, "'$&")}"`;

/** Participants as CSV (masked numbers, public names only). */
export async function GET(_req: Request, ctx: RouteContext<"/competitions/[id]/participants.csv">) {
  const supabase = await createClient();
  const { data: claims } = await supabase.auth.getClaims();
  if (claims?.claims?.aal !== "aal2") return new NextResponse("Not allowed", { status: 403 });
  const { data: roles } = await supabase.rpc("staff_my_roles");
  if (!canUse((roles ?? []) as StaffRole[], "competitions")) return new NextResponse("Not allowed", { status: 403 });

  const { id } = await ctx.params;
  const { data, error } = await supabase.rpc("staff_competition_participants", { p_competition_id: id });
  if (error) return new NextResponse("Not allowed", { status: 403 });

  const lines = [
    ["reference", "public_name", "phone_masked", "entry_status", "account_status", "joined_at"].join(","),
    ...((data ?? []) as Row[]).map((r) =>
      [r.reference, r.public_name, r.phone_masked, r.participation_status, r.account_status, r.joined_at].map(cell).join(","),
    ),
  ];
  return new NextResponse(lines.join("\n") + "\n", {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="participants-${id.slice(0, 8)}.csv"`,
      "Cache-Control": "no-store",
    },
  });
}
