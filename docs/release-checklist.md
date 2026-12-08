# Go-live checklist (closed beta)

Work through this in order. Items marked **(you)** need your accounts or decisions; everything else is already in the repository.

## 1. Accounts and decisions (you)
- [ ] Revoke or restrict the old Google Maps key; it is still in the git history.
- [ ] Choose the Supabase region and plan, and the app name and logo.
- [ ] Get counsel's sign-off on CNIC retention (30 days proposed), the privacy policy and terms (drafts are in the app), and the hosting region.
- [ ] Complete Meta business verification and get the WhatsApp Authentication template approved.
- [ ] Set up Google Play Console and Apple Developer accounts.

## 2. Backend (staging first, then production)
- [ ] Create the Supabase project, then `supabase link` and `supabase db push`. Run `seed.sql` on staging only.
- [ ] Auth: enable phone sign-in (OTP length 6, expiry 300 s), disable email sign-ups, enable TOTP MFA, set rate limits.
- [ ] Deploy the Edge Functions: `whatsapp-otp-hook`, `identity-upload`, `identity-view`, `delete-account`, `admin-invite`, `purge-identity-files`.
- [ ] Set secrets: the `WHATSAPP_*` values, `SEND_SMS_HOOK_SECRETS`, `CNIC_HASH_KEY` (permanent, different per project), `CRON_SECRET`, `ADMIN_URL`.
- [ ] Vault: add `project_url` and `cron_secret`. Check that the 3 cron jobs exist (`select * from cron.job`).
- [ ] Turn on the Send SMS hook.
- [ ] Production: enable point-in-time recovery, then do a test restore.
- [ ] Run the Security and Performance Advisors and fix every finding.
- [ ] Invite the first admin, enrol TOTP, and grant the role (see `supabase/README.md`).

## 3. Staff dashboard
- [ ] Deploy `admin/` (for example to Vercel) with `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` only.
- [ ] Set `ADMIN_URL` on the Supabase project to the dashboard's address (used in invitation links).
- [ ] Check that `https://<dashboard>/delete-account` works, and put that link in the Play Console data safety form.

## 4. App builds
- [ ] Add the repository secrets listed in `.github/workflows/release.yml` (keystore and Supabase URL/key per flavour).
- [ ] Run **Release (Android)** for staging and upload the `.aab` to Play internal testing. Keep the `build/symbols` artifact.
- [ ] iOS: set up Xcode schemes and signing (not done yet), then upload to TestFlight.
- [ ] Turn on maintenance mode in Settings and check the app shows it, then turn it off. Do the same with the minimum version.

## 5. Checks on real devices
- [ ] Register on a real number: the WhatsApp code arrives, and the edge logs show `***1234` only.
- [ ] Upload a CNIC with real photos, then open the file from storage and confirm it has no EXIF or GPS data.
- [ ] Approve and reject from the dashboard; the app updates live and notifications arrive.
- [ ] Join a competition; check My Games; publish a demo result; check Results.
- [ ] Delete an account in the app and on the web.
- [ ] Test on low-end Android (2 GB RAM), with 200% text size, TalkBack and VoiceOver, and dark mode.

## 6. Store submission
- [ ] Use the listing text and data disclosures in `docs/store-listing.md` (after review).
- [ ] Set up a review-only test number on the review build's project, and remove it afterwards.
- [ ] Phase 8 stays blocked: no real prizes, money or winner selection without written legal, provider and store approval.
