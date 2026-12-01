import { Card } from "@/components/ui";

import { signOut } from "../login/actions";
import { MfaForm } from "./mfa-form";

export default function MfaPage() {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <Card className="w-full max-w-sm">
        <h1 className="mb-4 text-xl font-semibold">Two-factor verification</h1>
        <MfaForm />
        <form action={signOut} className="mt-4 text-center">
          <button className="text-sm text-slate-500 underline">Sign out</button>
        </form>
      </Card>
    </main>
  );
}
