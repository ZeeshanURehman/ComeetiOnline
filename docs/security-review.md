# Security review (Phase 7)

This is the engineering security review before the closed beta. It is not a penetration test or legal advice. Each control below lists where it is enforced and which tests show it works.

## What is protected

| Asset | Why it matters |
|---|---|
| CNIC images, CNIC number | Government identity; the most sensitive data held |
| WhatsApp numbers, names, photos | Personal data |
| Account status | Gates access to competitions |
| Participation and results | Fairness and integrity of competitions |
| Staff powers | Approving identities, publishing results, suspending users |

## Controls and evidence

| Control | Enforced in | Evidence |
|---|---|---|
| RLS on every table; anon can read only `app_config` and cannot write | Migrations | `01_security`: 14 checks |
| Every view applies the caller's RLS (`security_invoker`) | Migrations | `01_security` |
| Privileged work only in `SECURITY DEFINER` functions with a pinned `search_path` | Migrations | `01_security` |
| Users can call only 5 read-only private helpers; internal functions are locked | `..._lockdown.sql` | `01_security` (exact list) |
| Account status moves only along valid steps, even for the database owner | `profiles_guard` trigger | `02_accounts` |
| Only Pakistani mobile numbers register; no codes are sent abroad | Auth trigger and WhatsApp hook | `02_accounts`; Deno hook tests |
| WhatsApp codes are created and checked by Supabase Auth; the hook verifies the signed webhook | `whatsapp-otp-hook` | Deno: forged signature refused |
| The CNIC number is never stored: keyed HMAC plus last 4 digits | `identity-upload` | Deno: number never passed on |
| CNIC photos lose all metadata on the phone and again on the server | App and `identity-upload` | Flutter and Deno metadata tests |
| The CNIC bucket has no storage policies; users cannot read, list or replace files | Storage migration | `01_security` |
| Staff open CNIC images only through 60-second links, each view logged with IP | `identity-view` | Deno; `05_staff_console` |
| Staff need a role and an MFA session (aal2) everywhere | `staff_can()`, proxy, `requireStaff`, functions | `02`, `05`, `07`; Vitest; Playwright |
| Staff see masked phone numbers only | Staff functions; the direct staff read policy was removed | `05_staff_console` |
| The audit log is append-only and readable only by admins through a function | Triggers; `admin_audit_log` | `02_accounts`, `07_admin_console` |
| Participation: approved only, open dates, one per user, cap under row lock | `participate()` | `03_competitions` |
| Winners are chosen by an admin and must be real participants; there is no random selection | `publish_result()` | `03_competitions` |
| Demo mode cannot be switched off without a migration | `app_config` check constraint | `07_admin_console` |
| Account deletion needs a fresh WhatsApp code; staff accounts are excluded | `delete-account` | Deno tests |
| No service-role or secret key, and no hardcoded token, in the app | Regression guard (CI) | `regression_guard_test` |
| No location, contacts or broad storage permissions; camera and photos on iOS only | Platform config and guard | Regression guard |
| Release builds are shrunk and obfuscated, and keys come from CI secrets | `build.gradle`, `release.yml` | Release workflow |
| Dashboard security headers: no framing, nosniff, no-referrer, HSTS | `next.config.ts` | Build |

## Residual risks and follow-ups

| Item | Risk | Plan |
|---|---|---|
| No lockout after 5 wrong codes per number | Code guessing; limited by 5-minute expiry and per-IP limits | Add a hook or Edge check before launch |
| CAPTCHA (Turnstile) not wired | Bulk code requests and cost | Add before public launch |
| No crash reporting | Failures go unseen | Add Sentry or Crashlytics (needs an account) |
| Push notifications not built | Users must open the app to see updates | Firebase project needed |
| No certificate pinning or root detection | A device-level attacker could inspect traffic | Accepted for the demo; review for real prizes |
| iOS dev, staging and prod schemes not set up | iOS builds point at whichever env file is passed | Add Xcode schemes |
| Not yet run on real Supabase, WhatsApp or devices | Untested integration | CI database and e2e jobs; staging beta |

## Before the beta

1. Run Supabase's Security and Performance Advisors on staging and fix every finding.
2. Run CI green on GitHub: database, functions, admin end-to-end and Flutter.
3. Have someone outside the team review the CNIC flow (an external pen test is recommended before real prizes).
4. Get counsel to confirm data retention, hosting region and the privacy text.
