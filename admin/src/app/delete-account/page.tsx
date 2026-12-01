import type { Metadata } from "next";

import { Card } from "@/components/ui";

import { DeleteForm } from "./delete-form";

export const metadata: Metadata = {
  title: "Delete your ComeetiOnline account",
  robots: { index: true, follow: false },
};

/** Public page for deleting an app account without the app (Google Play requirement). */
export default function DeleteAccountPage() {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <Card className="w-full max-w-md">
        <h1 className="mb-2 text-xl font-semibold">Delete your account</h1>
        <p className="mb-3 text-sm text-slate-600">This permanently removes:</p>
        <ul className="mb-3 list-disc space-y-1 pl-5 text-sm text-slate-700">
          <li>your profile, name and picture</li>
          <li>your CNIC photos and verification records</li>
          <li>your notifications and support requests</li>
        </ul>
        <p className="mb-5 text-sm text-slate-600">
          Past competition entries stay without your name, so published results remain accurate. You can also delete your
          account in the app under Profile.
        </p>
        <DeleteForm />
      </Card>
    </main>
  );
}
