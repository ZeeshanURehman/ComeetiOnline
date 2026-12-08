// Who may see what. Pure functions, unit-tested; the database enforces the
// same rules (RLS and staff functions), this only shapes the interface.

export type StaffRole = "support" | "verification_staff" | "editor" | "admin";

export type Module =
  | "overview"
  | "review"
  | "users"
  | "competitions"
  | "notifications"
  | "support"
  | "audit"
  | "staff"
  | "settings";

const MODULE_ROLES: Record<Module, StaffRole[]> = {
  overview: ["support", "verification_staff", "editor", "admin"],
  review: ["verification_staff", "admin"],
  users: ["support", "verification_staff", "admin"],
  competitions: ["editor", "admin"],
  notifications: ["editor", "admin"],
  support: ["support", "admin"],
  audit: ["admin"],
  staff: ["admin"],
  settings: ["admin"],
};

export const MODULE_LABELS: Record<Module, string> = {
  overview: "Overview",
  review: "CNIC review",
  users: "Users",
  competitions: "Competitions",
  notifications: "Notifications",
  support: "Support inbox",
  audit: "Audit log",
  staff: "Staff",
  settings: "Settings",
};

export const MODULE_PATHS: Record<Module, string> = {
  overview: "/",
  review: "/review",
  users: "/users",
  competitions: "/competitions",
  notifications: "/notifications",
  support: "/support",
  audit: "/audit",
  staff: "/staff",
  settings: "/settings",
};

export function canUse(roles: readonly StaffRole[], module: Module): boolean {
  return MODULE_ROLES[module].some((r) => roles.includes(r));
}

export function modulesFor(roles: readonly StaffRole[]): Module[] {
  return (Object.keys(MODULE_ROLES) as Module[]).filter((m) => canUse(roles, m));
}

/** Pages reachable without a full staff session. */
/** Includes the public account-deletion page for app users (Google Play). */
export const PUBLIC_PATHS = ["/login", "/mfa", "/no-access", "/delete-account"];

export type Gate = "ok" | "login" | "mfa";

/**
 * Where the proxy sends a request: every staff page needs a signed-in user
 * whose session passed TOTP (aal2). The login and MFA pages themselves stay
 * reachable so the user can get there.
 */
export function gate(path: string, signedIn: boolean, aal: string | undefined): Gate {
  const isPublic = PUBLIC_PATHS.some((p) => path === p || path.startsWith(`${p}/`));
  if (isPublic) return "ok";
  if (!signedIn) return "login";
  if (aal !== "aal2") return "mfa";
  return "ok";
}

/** "0300 1234567", "+92 300 1234567" -> "+923001234567"; null if not a Pakistani mobile. */
export function normalizePakistaniMobile(input: string): string | null {
  const digits = input.replace(/[\s\-()]/g, "");
  const match = /^(?:\+?92|0)?(3\d{9})$/.exec(digits);
  return match ? `+92${match[1]}` : null;
}
