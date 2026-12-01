"use client";

import { useEffect, useState, useTransition } from "react";

import { Alert, Button } from "@/components/ui";

import { openImages, type ImageLinks } from "./actions";

/**
 * CNIC images are not loaded with the page. Staff open them on purpose; each
 * opening is logged, and the links stop working after 60 seconds.
 */
export function ImageViewer({ submissionId, available }: { submissionId: string; available: boolean }) {
  const [links, setLinks] = useState<ImageLinks | null>(null);
  const [expiresAt, setExpiresAt] = useState(0);
  const [now, setNow] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [pending, start] = useTransition();
  const secondsLeft = Math.max(0, Math.ceil((expiresAt - now) / 1000));

  useEffect(() => {
    if (!expiresAt) return;
    const t = setInterval(() => {
      const current = Date.now();
      setNow(current);
      if (current >= expiresAt) clearInterval(t);
    }, 1000);
    return () => clearInterval(t);
  }, [expiresAt]);

  if (!available) {
    return <Alert kind="info">The images were deleted after the retention period. The decision record remains.</Alert>;
  }

  const open = () =>
    start(async () => {
      setError(null);
      const result = await openImages(submissionId);
      if ("error" in result) return setError(result.error);
      const opened = Date.now();
      setLinks(result);
      setNow(opened);
      setExpiresAt(opened + result.expiresIn * 1000);
    });

  return (
    <div>
      {error && <Alert>{error}</Alert>}
      {links ? (
        <>
          <p className="mb-2 text-xs text-slate-500" aria-live="polite">
            {secondsLeft > 0
              ? `Links expire in ${secondsLeft} s. Already-loaded images stay on screen until you leave the page.`
              : "Links expired. Open again to reload (this is logged)."}
          </p>
          <div className="grid gap-4 md:grid-cols-2">
            {(["front", "back"] as const).map((side) => (
              <figure key={side}>
                {/* eslint-disable-next-line @next/next/no-img-element -- short-lived signed URL, must not be cached or optimised */}
                <img
                  src={links[side]}
                  alt={`CNIC ${side}`}
                  referrerPolicy="no-referrer"
                  className="w-full rounded-lg border border-slate-200"
                />
                <figcaption className="mt-1 text-xs capitalize text-slate-500">{side}</figcaption>
              </figure>
            ))}
          </div>
          {secondsLeft === 0 && (
            <Button variant="secondary" className="mt-3" onClick={open} disabled={pending}>
              Open again
            </Button>
          )}
        </>
      ) : (
        <Button onClick={open} disabled={pending}>
          {pending ? "Opening…" : "Open CNIC images (logged)"}
        </Button>
      )}
    </div>
  );
}
