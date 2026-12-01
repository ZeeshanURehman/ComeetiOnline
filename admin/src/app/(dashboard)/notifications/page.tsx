import { Button, Card, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

import { sendNotification } from "../admin-actions";

interface Sent {
  id: string;
  user_id: string | null;
  type: string;
  title: string;
  body: string;
  created_at: string;
}

export default async function NotificationsPage({ searchParams }: PageProps<"/notifications">) {
  await requireStaff("notifications");
  const { ok, error } = await searchParams;
  const supabase = await createClient();
  const { data } = await supabase.rpc("staff_recent_notifications", { p_limit: 30 });
  const recent = (data ?? []) as Sent[];

  return (
    <>
      <PageHeader title="Notifications" />
      <Flash ok={typeof ok === "string" ? ok : undefined} error={typeof error === "string" ? error : undefined} />
      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <h2 className="mb-3 font-semibold">Send to all approved users</h2>
          <form action={sendNotification} className="space-y-3">
            <Field label="Type">
              <select name="type" className={inputClass} defaultValue="competition">
                <option value="competition">Competition</option>
                <option value="result">Result</option>
                <option value="account">Account</option>
              </select>
            </Field>
            <Field label="Title">
              <input name="title" required maxLength={120} className={inputClass} />
            </Field>
            <Field label="Message" hint="Plain language. Never include personal data.">
              <textarea name="body" required maxLength={1000} rows={3} className={inputClass} />
            </Field>
            <Field label="Opens in the app">
              <select name="link" className={inputClass} defaultValue="/home">
                <option value="">Nothing</option>
                <option value="/home">Home</option>
                <option value="/my-games">My Games</option>
                <option value="/results">Results</option>
                <option value="/profile">Profile</option>
              </select>
            </Field>
            <Button type="submit">Send</Button>
          </form>
        </Card>
        <Card>
          <h2 className="mb-3 font-semibold">Recent</h2>
          <ul className="space-y-3 text-sm">
            {recent.map((n) => (
              <li key={n.id} className="border-b border-slate-100 pb-2">
                <p className="font-medium">{n.title}</p>
                <p className="text-slate-600">{n.body}</p>
                <p className="text-xs text-slate-500">
                  {n.user_id ? "One user" : "All approved users"} · {n.type} · {formatPkt(n.created_at)}
                </p>
              </li>
            ))}
          </ul>
        </Card>
      </div>
    </>
  );
}
