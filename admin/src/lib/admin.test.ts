import { describe, expect, it } from "vitest";

import { canUse, gate, modulesFor, normalizePakistaniMobile } from "./access";
import { isEditable, nextStatuses } from "./competitions";
import { formatPkr, formatPkt, isoToPktInput, pktInputToIso } from "./format";
import { competitionSchema, reviewSchema, rulesSchema } from "./validation";

describe("access", () => {
  it("only verification staff and admins can use CNIC review", () => {
    expect(canUse(["verification_staff"], "review")).toBe(true);
    expect(canUse(["admin"], "review")).toBe(true);
    expect(canUse(["editor"], "review")).toBe(false);
    expect(canUse(["support"], "review")).toBe(false);
  });

  it("audit log, staff and settings are admin-only", () => {
    for (const m of ["audit", "staff", "settings"] as const) {
      expect(canUse(["admin"], m)).toBe(true);
      expect(canUse(["editor", "support", "verification_staff"], m)).toBe(false);
    }
  });

  it("only editors and admins can manage competitions", () => {
    expect(canUse(["editor"], "competitions")).toBe(true);
    expect(canUse(["verification_staff"], "competitions")).toBe(false);
  });

  it("each role sees only its modules", () => {
    expect(modulesFor(["support"])).toEqual(["overview", "users", "support"]);
    expect(modulesFor(["editor"])).toEqual(["overview", "competitions", "notifications"]);
    expect(modulesFor(["verification_staff"])).toEqual(["overview", "review", "users"]);
    expect(modulesFor(["admin"])).toEqual([
      "overview", "review", "users", "competitions", "notifications", "support", "audit", "staff", "settings",
    ]);
    expect(modulesFor([])).toEqual([]);
  });

  it("every staff page needs a signed-in, MFA-verified session", () => {
    expect(gate("/review", false, undefined)).toBe("login");
    expect(gate("/review", true, "aal1")).toBe("mfa");
    expect(gate("/review", true, "aal2")).toBe("ok");
    expect(gate("/", true, "aal1")).toBe("mfa");
    expect(gate("/login", false, undefined)).toBe("ok");
    expect(gate("/mfa", true, "aal1")).toBe("ok");
    expect(gate("/mfaX", true, "aal1")).toBe("mfa");
  });
});

describe("competition statuses", () => {
  it("matches the database transitions", () => {
    expect(nextStatuses("draft")).toEqual(["scheduled", "cancelled"]);
    expect(nextStatuses("open")).toEqual(["closed", "cancelled"]);
    expect(nextStatuses("closed")).not.toContain("results_published");
    expect(nextStatuses("results_published")).toEqual([]);
  });

  it("locks details once open", () => {
    expect(isEditable("draft")).toBe(true);
    expect(isEditable("scheduled")).toBe(true);
    expect(isEditable("open")).toBe(false);
  });
});

describe("Pakistan time and PKR", () => {
  it("reads datetime-local input as PKT (UTC+5)", () => {
    expect(pktInputToIso("2026-12-15T21:00")).toBe("2026-12-15T16:00:00.000Z");
    expect(pktInputToIso("15/12/2026")).toBeNull();
  });

  it("round-trips back to the input value", () => {
    expect(isoToPktInput("2026-12-15T16:00:00.000Z")).toBe("2026-12-15T21:00");
  });

  it("formats dates and money like the app", () => {
    expect(formatPkt("2026-12-15T16:00:00.000Z")).toBe("15 Dec 2026, 9:00 PM PKT");
    expect(formatPkr(150000)).toBe("Rs 150,000");
  });
});

describe("validation", () => {
  const base = {
    title: "Demo: Smart TV",
    prize_title: "55-inch TV",
    description: "",
    prize_value_pkr: "150000",
    opens_at: "2026-12-15T09:00",
    closes_at: "2026-12-20T21:00",
    featured_rank: "",
    max_participants: "",
  };

  it("accepts a valid competition and converts types", () => {
    const r = competitionSchema.parse(base);
    expect(r.prize_value_pkr).toBe(150000);
    expect(r.featured_rank).toBeNull();
    expect(r.opens_at).toBe("2026-12-15T04:00:00.000Z");
  });

  it("rejects closing before opening, zero prizes and bad featured ranks", () => {
    expect(competitionSchema.safeParse({ ...base, closes_at: "2026-12-14T09:00" }).success).toBe(false);
    expect(competitionSchema.safeParse({ ...base, prize_value_pkr: "0" }).success).toBe(false);
    expect(competitionSchema.safeParse({ ...base, featured_rank: "6" }).success).toBe(false);
  });

  it("does not accept a fee or any money field", () => {
    const r = competitionSchema.parse({ ...base, entry_fee: "500" } as never);
    expect(r).not.toHaveProperty("entry_fee");
  });

  it("requires dates to approve and a reason to reject", () => {
    expect(reviewSchema.safeParse({ decision: "approved", date_of_birth: "", cnic_expiry: "2030-01-01" }).success).toBe(false);
    expect(reviewSchema.safeParse({ decision: "rejected", reason: "" }).success).toBe(false);
    expect(reviewSchema.safeParse({ decision: "rejected", reason: "blurry" }).success).toBe(true);
  });

  it("keeps the minimum age at 18 or more", () => {
    expect(rulesSchema.safeParse({ rules_text: "Demo rules text", min_age: "16" }).success).toBe(false);
  });
});

describe("public account deletion page", () => {
  it("is reachable without a staff session", () => {
    expect(gate("/delete-account", false, undefined)).toBe("ok");
  });

  it("accepts Pakistani mobile numbers only", () => {
    expect(normalizePakistaniMobile("0300 1234567")).toBe("+923001234567");
    expect(normalizePakistaniMobile("+92 300 1234567")).toBe("+923001234567");
    expect(normalizePakistaniMobile("042 1234567")).toBeNull();
  });
});
