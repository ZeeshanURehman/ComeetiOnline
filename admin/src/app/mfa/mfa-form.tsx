"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";

import { Alert, Button, Field, inputClass } from "@/components/ui";
import { createClient } from "@/lib/supabase/client";

type Mode =
  | { kind: "loading" }
  | { kind: "enrol"; factorId: string; qr: string; secret: string }
  | { kind: "verify"; factorId: string }
  | { kind: "error"; message: string };

/**
 * Two-factor step for every staff session. First sign-in: set up an
 * authenticator app from a QR code. After that: enter its 6-digit code.
 */
export function MfaForm() {
  const router = useRouter();
  const [mode, setMode] = useState<Mode>({ kind: "loading" });
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const supabase = createClient();
    (async () => {
      const { data, error } = await supabase.auth.mfa.listFactors();
      if (error) return setMode({ kind: "error", message: "Please sign in again." });
      const verified = data.totp.find((f) => f.status === "verified");
      if (verified) return setMode({ kind: "verify", factorId: verified.id });

      // Remove half-finished enrolments, then start a fresh one.
      for (const f of data.all.filter((f) => f.factor_type === "totp" && f.status !== "verified")) {
        await supabase.auth.mfa.unenroll({ factorId: f.id });
      }
      const enrol = await supabase.auth.mfa.enroll({ factorType: "totp", friendlyName: "Authenticator app" });
      if (enrol.error || !enrol.data) return setMode({ kind: "error", message: "Could not start two-factor setup." });
      setMode({ kind: "enrol", factorId: enrol.data.id, qr: enrol.data.totp.qr_code, secret: enrol.data.totp.secret });
    })();
  }, []);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (mode.kind !== "enrol" && mode.kind !== "verify") return;
    setBusy(true);
    setError(null);
    const { error } = await createClient().auth.mfa.challengeAndVerify({ factorId: mode.factorId, code: code.trim() });
    setBusy(false);
    if (error) {
      setCode("");
      return setError("That code did not work. Enter the current code from your authenticator app.");
    }
    router.replace("/");
    router.refresh();
  }

  if (mode.kind === "loading") return <p className="text-sm text-slate-500">Loading…</p>;
  if (mode.kind === "error") return <Alert>{mode.message}</Alert>;

  return (
    <form onSubmit={submit} className="space-y-4">
      {mode.kind === "enrol" ? (
        <>
          <p className="text-sm text-slate-600">
            Two-factor sign-in is required for staff. Scan this code with an authenticator app (for example Google
            Authenticator or Microsoft Authenticator), then enter the 6-digit code it shows.
          </p>
          {/* eslint-disable-next-line @next/next/no-img-element -- data URI from Supabase */}
          <img src={mode.qr} alt="QR code for your authenticator app" className="mx-auto h-44 w-44" />
          <p className="break-all text-center font-mono text-xs text-slate-500">Or enter this key: {mode.secret}</p>
        </>
      ) : (
        <p className="text-sm text-slate-600">Enter the 6-digit code from your authenticator app.</p>
      )}
      {error && <Alert>{error}</Alert>}
      <Field label="Code">
        <input
          value={code}
          onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
          inputMode="numeric"
          autoComplete="one-time-code"
          required
          pattern="\d{6}"
          className={`${inputClass} text-center text-lg tracking-[0.5em]`}
          aria-label="Six-digit code"
        />
      </Field>
      <Button type="submit" disabled={busy || code.length !== 6} className="w-full">
        {busy ? "Checking…" : "Verify"}
      </Button>
    </form>
  );
}
