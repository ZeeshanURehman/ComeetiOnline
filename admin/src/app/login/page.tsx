import { Alert, Button, Card, Field, inputClass } from "@/components/ui";

import { signIn } from "./actions";

const messages: Record<string, string> = {
  invalid: "Email or password is incorrect.",
  missing: "Enter your email and password.",
};

export default async function LoginPage({ searchParams }: PageProps<"/login">) {
  const { error } = await searchParams;
  const message = typeof error === "string" ? messages[error] : undefined;
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <Card className="w-full max-w-sm">
        <h1 className="mb-1 text-xl font-semibold">Staff sign in</h1>
        <p className="mb-5 text-sm text-slate-500">ComeetiOnline dashboard. Accounts are by invitation only.</p>
        {message && <Alert>{message}</Alert>}
        <form action={signIn} className="space-y-4">
          <Field label="Email">
            <input name="email" type="email" autoComplete="username" required className={inputClass} />
          </Field>
          <Field label="Password">
            <input name="password" type="password" autoComplete="current-password" required className={inputClass} />
          </Field>
          <Button type="submit" className="w-full">Continue</Button>
        </form>
      </Card>
    </main>
  );
}
