import { Button, Card, Flash, PageHeader } from "@/components/ui";
import { requireStaff } from "@/lib/auth";

import { createCompetition } from "../actions";
import { CompetitionFields } from "../competition-fields";

export default async function NewCompetitionPage({ searchParams }: PageProps<"/competitions/new">) {
  await requireStaff("competitions");
  const { error } = await searchParams;
  return (
    <>
      <PageHeader title="New competition" />
      <Flash error={typeof error === "string" ? error : undefined} />
      <Card>
        <p className="mb-4 text-sm text-slate-600">
          New competitions start as drafts and are always marked Demo. Entry is free; there is no fee field.
        </p>
        <form action={createCompetition} className="space-y-5">
          <CompetitionFields />
          <Button type="submit">Create draft</Button>
        </form>
      </Card>
    </>
  );
}
