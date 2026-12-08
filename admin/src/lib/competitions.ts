// Competition status rules as the dashboard shows them. The database trigger
// (competitions_guard) enforces the same transitions.

export type CompetitionStatus = "draft" | "scheduled" | "open" | "closed" | "results_published" | "cancelled";

const NEXT: Record<CompetitionStatus, CompetitionStatus[]> = {
  draft: ["scheduled", "cancelled"],
  scheduled: ["draft", "open", "cancelled"],
  open: ["closed", "cancelled"],
  // results_published is reached only through "Publish result" (Phase 6).
  closed: ["cancelled"],
  results_published: [],
  cancelled: [],
};

/** Status buttons to offer an editor for a competition in [status]. */
export function nextStatuses(status: CompetitionStatus): CompetitionStatus[] {
  return NEXT[status];
}

/** Prize details can be edited only before a competition opens. */
export function isEditable(status: CompetitionStatus): boolean {
  return status === "draft" || status === "scheduled";
}

export const STATUS_LABELS: Record<CompetitionStatus, string> = {
  draft: "Draft",
  scheduled: "Scheduled",
  open: "Open",
  closed: "Closed",
  results_published: "Result published",
  cancelled: "Cancelled",
};

export const ACTION_LABELS: Partial<Record<CompetitionStatus, string>> = {
  draft: "Move back to draft",
  scheduled: "Schedule",
  open: "Open now",
  closed: "Close now",
  cancelled: "Cancel competition",
};

export interface Competition {
  id: string;
  title: string;
  prize_title: string;
  description: string;
  prize_value_pkr: number;
  opens_at: string;
  closes_at: string;
  status: CompetitionStatus;
  featured_rank: number | null;
  max_participants: number | null;
  rules_id: string | null;
  is_demo: boolean;
}
