import Link from "next/link";
import { notFound } from "next/navigation";

import { Button, Card, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

import { replyTicket } from "../../admin-actions";

interface Message {
  body: string;
  created_at: string;
  author_id: string | null;
}

export default async function TicketPage({ params, searchParams }: PageProps<"/support/[id]">) {
  await requireStaff("support");
  const { id } = await params;
  const sp = await searchParams;
  const supabase = await createClient();
  const { data: ticket } = await supabase
    .from("support_tickets")
    .select("id, subject, status, user_id, created_at")
    .eq("id", id)
    .maybeSingle();
  if (!ticket) notFound();
  const { data: messages } = await supabase
    .from("ticket_messages")
    .select("body, created_at, author_id")
    .eq("ticket_id", id)
    .order("created_at");

  return (
    <>
      <PageHeader title={ticket.subject}>
        <Link href="/support" className="text-sm underline">Inbox</Link>
      </PageHeader>
      <Flash ok={typeof sp.ok === "string" ? sp.ok : undefined} error={typeof sp.error === "string" ? sp.error : undefined} />
      <Card className="mb-6">
        <ul className="space-y-3">
          {((messages ?? []) as Message[]).map((m, i) => {
            const fromUser = m.author_id === ticket.user_id;
            return (
              <li key={i} className={`max-w-xl rounded-lg p-3 text-sm ${fromUser ? "bg-slate-100" : "ml-auto bg-blue-50"}`}>
                <p className="whitespace-pre-wrap">{m.body}</p>
                <p className="mt-1 text-xs text-slate-500">{fromUser ? "User" : "Staff"} · {formatPkt(m.created_at)}</p>
              </li>
            );
          })}
        </ul>
      </Card>
      <Card>
        <form action={replyTicket.bind(null, id)} className="space-y-3">
          <Field label="Reply" hint="The user is notified in the app. Do not ask for passwords, codes or CNIC photos here.">
            <textarea name="body" rows={4} maxLength={4000} className={inputClass} />
          </Field>
          <Field label="Status after sending">
            <select name="status" defaultValue="waiting_on_user" className={`${inputClass} max-w-xs`}>
              <option value="waiting_on_user">Waiting for user</option>
              <option value="open">Open</option>
              <option value="resolved">Resolved</option>
            </select>
          </Field>
          <Button type="submit">Send</Button>
        </form>
      </Card>
    </>
  );
}
