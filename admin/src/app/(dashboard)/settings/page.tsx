import { Alert, Button, Card, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";

import { updateSettings } from "../admin-actions";

interface Config {
  demo_mode: boolean;
  min_app_version: string;
  maintenance: boolean;
  terms_version: string;
  min_age: number;
  cnic_retention_days: number;
  max_cnic_attempts: number;
}

export default async function SettingsPage({ searchParams }: PageProps<"/settings">) {
  await requireStaff("settings");
  const sp = await searchParams;
  const supabase = await createClient();
  const { data } = await supabase.from("app_config").select("*").single();
  const c = data as Config;

  return (
    <>
      <PageHeader title="Settings" />
      <Flash ok={typeof sp.ok === "string" ? sp.ok : undefined} error={typeof sp.error === "string" ? sp.error : undefined} />
      <Alert kind="info">
        Demo mode is <strong>{c.demo_mode ? "on" : "off"}</strong>. It cannot be switched off here: that needs a database
        change after legal, provider and app store approval. Minimum age is {c.min_age}.
      </Alert>
      <Card className="max-w-xl">
        <form action={updateSettings} className="space-y-4">
          <Field label="Minimum app version" hint="Older apps are asked to update.">
            <input name="min_app_version" defaultValue={c.min_app_version} pattern="\d+\.\d+\.\d+" required className={inputClass} />
          </Field>
          <Field label="Terms version" hint="Changing it asks users to accept the terms again.">
            <input name="terms_version" defaultValue={c.terms_version} required maxLength={40} className={inputClass} />
          </Field>
          <Field label="Delete CNIC images after (days)" hint="Counted from the review decision. Confirm with counsel before changing.">
            <input name="cnic_retention_days" type="number" min={1} max={3650} defaultValue={c.cnic_retention_days} className={inputClass} />
          </Field>
          <Field label="CNIC upload attempts per user">
            <input name="max_cnic_attempts" type="number" min={1} max={10} defaultValue={c.max_cnic_attempts} className={inputClass} />
          </Field>
          <label className="flex items-center gap-2 text-sm">
            <input type="checkbox" name="maintenance" defaultChecked={c.maintenance} /> Maintenance mode
          </label>
          <Button type="submit">Save settings</Button>
        </form>
      </Card>
    </>
  );
}
