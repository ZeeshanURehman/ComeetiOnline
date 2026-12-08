// Pakistan time (PKT, UTC+5, no seasonal clock change) and PKR helpers.

const PKT_OFFSET = "+05:00";

/** "2026-12-15T21:00" typed in a datetime-local field (PKT) -> ISO instant. */
export function pktInputToIso(value: string): string | null {
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(value)) return null;
  const date = new Date(`${value}:00${PKT_OFFSET}`);
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
}

/** ISO instant -> "2026-12-15T21:00" in PKT, for a datetime-local field. */
export function isoToPktInput(iso: string): string {
  const shifted = new Date(new Date(iso).getTime() + 5 * 60 * 60 * 1000);
  return shifted.toISOString().slice(0, 16);
}

/** "15 Dec 2026, 9:00 PM PKT" */
export function formatPkt(iso: string): string {
  const text = new Intl.DateTimeFormat("en-GB", {
    timeZone: "Asia/Karachi",
    day: "numeric",
    month: "short",
    year: "numeric",
    hour: "numeric",
    minute: "2-digit",
    hour12: true,
  }).format(new Date(iso));
  return `${text.replace(/\bam\b/, "AM").replace(/\bpm\b/, "PM")} PKT`;
}

/** "Rs 150,000" (Western grouping, as in the app). */
export function formatPkr(amount: number): string {
  return `Rs ${Math.round(amount).toLocaleString("en-US")}`;
}
