import Link from "next/link";
import { Card } from "@/components/ui";

import { signOut } from "../login/actions";

export default function NoAccessPage() {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <Card className="w-full max-w-sm text-center">
        <h1 className="mb-2 text-xl font-semibold">No access</h1>
        <p className="mb-4 text-sm text-slate-600">
          Your account does not have a staff role for this page. Ask an administrator if you need access.
        </p>
        <div className="flex justify-center gap-4">
          <Link href="/" className="text-sm underline">Dashboard</Link>
          <form action={signOut}>
            <button className="text-sm underline">Sign out</button>
          </form>
        </div>
      </Card>
    </main>
  );
}
