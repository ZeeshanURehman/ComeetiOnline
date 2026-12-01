"use client";

import { useState } from "react";

import { Alert, Button, Field, inputClass } from "@/components/ui";
import { normalizePakistaniMobile } from "@/lib/access";
import { createClient } from "@/lib/supabase/client";

type Step = "phone" | "code" | "done";

/**
 * Deletes an app account from the web: WhatsApp code to the account's number,
 * then the same delete-account function the app uses (it requires the fresh
 * code). Unknown numbers get no code.
 */
export function DeleteForm() {
  const [step, setStep] = useState<Step>("phone");
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [understood, setUnderstood] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const supabase = createClient();

  async function sendCode(e: React.FormEvent) {
    e.preventDefault();
    const e164 = normalizePakistaniMobile(phone);
    if (!e164) return setError("Enter the Pakistani mobile number of your account, e.g. 0300 1234567.");
    setBusy(true);
    setError(null);
    const { error } = await supabase.auth.signInWithOtp({ phone: e164, options: { shouldCreateUser: false } });
    setBusy(false);
    // Same answer whether or not the number has an account.
    if (error && error.code !== "otp_disabled") return setError("The code could not be sent. Try again in a minute.");
    setPhone(e164);
    setStep("code");
  }

  async function confirmDelete(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    const verified = await supabase.auth.verifyOtp({ phone, token: code.trim(), type: "sms" });
    if (verified.error) {
      setBusy(false);
      return setError("That code is wrong or has expired.");
    }
    const { error } = await supabase.functions.invoke("delete-account", { body: { confirm: "DELETE" } });
    await supabase.auth.signOut({ scope: "local" });
    setBusy(false);
    if (error) return setError("The account could not be deleted. Contact support from the app.");
    setStep("done");
  }

  if (step === "done") {
    return <Alert kind="success">Your account has been deleted.</Alert>;
  }

  return (
    <>
      {error && <Alert>{error}</Alert>}
      {step === "phone" ? (
        <form onSubmit={sendCode} className="space-y-4">
          <Field label="WhatsApp number of your account">
            <input value={phone} onChange={(e) => setPhone(e.target.value)} inputMode="tel" required className={inputClass} />
          </Field>
          <label className="flex items-start gap-2 text-sm">
            <input type="checkbox" checked={understood} onChange={(e) => setUnderstood(e.target.checked)} className="mt-1" />
            I understand that deleting my account cannot be undone.
          </label>
          <Button type="submit" disabled={busy || !understood} className="w-full">Send code to WhatsApp</Button>
        </form>
      ) : (
        <form onSubmit={confirmDelete} className="space-y-4">
          <p className="text-sm text-slate-600">If this number has an account, we sent a 6-digit code to it on WhatsApp.</p>
          <Field label="Code">
            <input
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
              inputMode="numeric"
              autoComplete="one-time-code"
              required
              className={`${inputClass} text-center tracking-[0.5em]`}
            />
          </Field>
          <Button type="submit" variant="danger" disabled={busy || code.length !== 6} className="w-full">
            Delete my account
          </Button>
        </form>
      )}
    </>
  );
}
