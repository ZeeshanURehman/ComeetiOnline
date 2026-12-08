import Link from "next/link";
import { notFound } from "next/navigation";

import { Badge, Button, Card, DemoBadge, Field, Flash, inputClass, PageHeader } from "@/components/ui";
import { canUse } from "@/lib/access";
import { requireStaff } from "@/lib/auth";
import { ACTION_LABELS, type Competition, isEditable, nextStatuses, STATUS_LABELS } from "@/lib/competitions";
import { SUPABASE_URL } from "@/lib/env";
import { formatPkt } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

import { publishResult } from "../../admin-actions";
import { addRules, deleteDraft, publishRules, removeImage, setStatus, updateCompetition, uploadImage } from "../actions";
import { CompetitionFields } from "../competition-fields";

interface Rules {
  id: string;
  version: number;
  rules_text: string;
  eligibility: { min_age?: number };
  published_at: string | null;
}

interface Participant {
  participation_id: string;
  reference: string;
  public_name: string;
  phone_masked: string;
  participation_status: string;
  joined_at: string;
}

interface Image {
  id: string;
  path: string;
  alt_text: string;
}

const publicImage = (path: string) => `${SUPABASE_URL}/storage/v1/object/public/prize-images/${path}`;

export default async function CompetitionPage({ params, searchParams }: PageProps<"/competitions/[id]">) {
  const staff = await requireStaff("competitions");
  const { id } = await params;
  const { ok, error } = await searchParams;
  const supabase = await createClient();

  const { data: competition } = await supabase.from("competitions").select("*").eq("id", id).maybeSingle();
  if (!competition) notFound();
  const c = competition as Competition;

  const [{ data: rules }, { data: images }] = await Promise.all([
    supabase.from("competition_rules").select("id, version, rules_text, eligibility, published_at").eq("competition_id", id).order("version", { ascending: false }),
    supabase.from("competition_images").select("id, path, alt_text").eq("competition_id", id).order("sort_order"),
  ]);
  const editable = isEditable(c.status);
  const { data: participantRows } = await supabase.rpc("staff_competition_participants", { p_competition_id: id });
  const participants = (participantRows ?? []) as Participant[];
  const canPublish = c.status === "closed" && canUse(staff.roles, "staff");

  return (
    <>
      <PageHeader title={c.title}>
        <Link href="/competitions" className="text-sm underline">All competitions</Link>
      </PageHeader>
      <Flash ok={typeof ok === "string" ? ok : undefined} error={typeof error === "string" ? error : undefined} />

      <div className="mb-6 flex flex-wrap items-center gap-3">
        <Badge tone="blue">{STATUS_LABELS[c.status]}</Badge>
        {c.is_demo && <DemoBadge />}
        <span className="text-sm text-slate-600">
          {formatPkt(c.opens_at)} to {formatPkt(c.closes_at)}
        </span>
        <div className="ml-auto flex flex-wrap gap-2">
          {nextStatuses(c.status).map((s) => (
            <form key={s} action={setStatus.bind(null, c.id, s)}>
              <Button variant={s === "cancelled" ? "danger" : "secondary"}>{ACTION_LABELS[s]}</Button>
            </form>
          ))}
          {c.status === "draft" && (
            <form action={deleteDraft.bind(null, c.id)}>
              <Button variant="secondary">Delete draft</Button>
            </form>
          )}
        </div>
      </div>

      <Card className="mb-6">
        <h2 className="mb-4 font-semibold">Details</h2>
        {!editable && <p className="mb-3 text-sm text-slate-600">Details are locked once a competition opens.</p>}
        <form action={updateCompetition.bind(null, c.id)} className="space-y-5">
          <CompetitionFields value={c} disabled={!editable} />
          {editable && <Button type="submit">Save changes</Button>}
        </form>
      </Card>

      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <h2 className="mb-4 font-semibold">Prize images</h2>
          <div className="mb-4 grid grid-cols-2 gap-3">
            {((images ?? []) as Image[]).map((img) => (
              <figure key={img.id} className="rounded-lg border border-slate-200 p-2">
                {/* eslint-disable-next-line @next/next/no-img-element -- Supabase public storage */}
                <img src={publicImage(img.path)} alt={img.alt_text} className="aspect-video w-full rounded object-cover" />
                <figcaption className="mt-1 text-xs text-slate-600">{img.alt_text}</figcaption>
                {editable && (
                  <form action={removeImage.bind(null, c.id, img.id, img.path)}>
                    <button className="mt-1 text-xs text-red-700 underline">Remove</button>
                  </form>
                )}
              </figure>
            ))}
          </div>
          {editable && (
            <form action={uploadImage.bind(null, c.id)} className="space-y-3">
              <Field label="Image" hint="JPEG, PNG or WebP, up to 5 MB, at least 1200 px wide">
                <input type="file" name="image" accept="image/jpeg,image/png,image/webp" required className="text-sm" />
              </Field>
              <Field label="Description for screen readers">
                <input name="alt_text" required minLength={3} maxLength={200} className={inputClass} />
              </Field>
              <Button type="submit" variant="secondary">Upload image</Button>
            </form>
          )}
        </Card>

        <Card>
          <h2 className="mb-4 font-semibold">Official rules</h2>
          <ul className="mb-4 space-y-3">
            {((rules ?? []) as Rules[]).map((r) => (
              <li key={r.id} className="rounded-lg border border-slate-200 p-3 text-sm">
                <div className="mb-1 flex items-center gap-2">
                  <strong>Version {r.version}</strong>
                  {r.published_at ? <Badge tone="green">Published</Badge> : <Badge tone="amber">Draft</Badge>}
                  {c.rules_id === r.id && <Badge tone="blue">In use</Badge>}
                  <span className="text-xs text-slate-500">Minimum age {r.eligibility.min_age ?? 18}</span>
                </div>
                <p className="whitespace-pre-wrap text-slate-700">{r.rules_text}</p>
                {!r.published_at && editable && (
                  <form action={publishRules.bind(null, c.id, r.id)} className="mt-2">
                    <Button variant="secondary">Publish this version</Button>
                  </form>
                )}
              </li>
            ))}
          </ul>
          {editable && (
            <form action={addRules.bind(null, c.id)} className="space-y-3">
              <Field label="New rules version">
                <textarea name="rules_text" rows={5} required minLength={10} className={inputClass}
                  defaultValue="DEMONSTRATION ONLY. This competition is not real and no prize will be awarded. Free to enter for verified members. One entry per member." />
              </Field>
              <Field label="Minimum age">
                <input name="min_age" type="number" min={18} max={100} defaultValue={18} className={`${inputClass} max-w-24`} />
              </Field>
              <Button type="submit" variant="secondary">Save rules draft</Button>
            </form>
          )}
        </Card>
      </div>

      <Card className="mt-6">
        <div className="mb-3 flex items-center justify-between">
          <h2 className="font-semibold">Participants ({participants.length})</h2>
          {participants.length > 0 && (
            <a href={`/competitions/${c.id}/participants.csv`} className="text-sm underline">Download CSV</a>
          )}
        </div>
        {participants.length === 0 ? (
          <p className="text-sm text-slate-500">No entries yet.</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="text-slate-500">
              <tr><th className="py-2">Reference</th><th>Name</th><th>WhatsApp</th><th>Entry</th><th>Joined</th></tr>
            </thead>
            <tbody>
              {participants.slice(0, 200).map((p) => (
                <tr key={p.participation_id} className="border-t border-slate-100">
                  <td className="py-2 font-mono text-xs">{p.reference}</td>
                  <td>{p.public_name}</td>
                  <td className="font-mono text-xs">{p.phone_masked}</td>
                  <td>{p.participation_status}</td>
                  <td>{formatPkt(p.joined_at)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Card>

      {canPublish && (
        <Card className="mt-6">
          <h2 className="mb-1 font-semibold">Publish demo result</h2>
          <p className="mb-4 text-sm text-slate-600">
            Choose the winning entry yourself, following the official rules. Nothing here picks a winner automatically.
            The result is marked Demo and every participant is notified.
          </p>
          <form action={publishResult.bind(null, c.id)} className="grid gap-4 md:grid-cols-2">
            <Field label="Winning entry">
              <select name="participation_id" required className={inputClass} defaultValue="">
                <option value="" disabled>Choose an entry</option>
                {participants.filter((p) => p.participation_status === "active").map((p) => (
                  <option key={p.participation_id} value={p.participation_id}>{p.reference} · {p.public_name}</option>
                ))}
              </select>
            </Field>
            <Field label="Public name" hint="First name and last initial, as shown in the app, e.g. Ali K.">
              <input name="display_name" required maxLength={40} className={inputClass} />
            </Field>
            <Field label="City">
              <input name="city" required maxLength={60} className={inputClass} />
            </Field>
            <Field label="Summary (optional)">
              <input name="summary" maxLength={2000} className={inputClass} />
            </Field>
            <div className="md:col-span-2">
              <Button type="submit">Publish result</Button>
            </div>
          </form>
        </Card>
      )}
    </>
  );
}
