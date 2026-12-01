# Supabase backend

Everything server-side lives here: schema migrations, security rules (RLS), server functions, scheduled jobs, Edge Functions, demo seed data and database tests.

| Folder | Contents |
|---|---|
| `migrations/` | Enums, tables, RLS policies, column grants, server functions, storage buckets, pg_cron jobs, final privilege lockdown |
| `functions/whatsapp-otp-hook/` | Supabase Auth "Send SMS" hook that delivers sign-in codes through the WhatsApp Cloud API |
| `functions/identity-upload/` | CNIC upload: checks the account may upload, validates both photos (type, size, dimensions), removes all metadata, stores them privately and records the submission. The CNIC number is kept only as a keyed hash plus the last 4 digits |
| `functions/purge-identity-files/` | Deletes CNIC images after the retention period (daily, from pg_cron) |
| `seed.sql` | Demo competitions for local and staging. **Never run on production.** |
| `tests/database/` | pgTAP tests: RLS coverage, roles, account statuses, CNIC review, participation, results |

## Security model in one paragraph

Every table has RLS. App users (`authenticated`) can read only their own rows, and can write only a handful of columns: their name and picture, notification read state, and support tickets. Everything that matters goes through `SECURITY DEFINER` functions that check the caller, including participating, CNIC review, competition status, results and suspension. Account status can only move along valid transitions, enforced by a trigger, even for the database owner. Staff functions need both a role in `staff_roles` and an MFA session (`aal2`). The audit log is append-only. The `identity-documents` bucket has no policies at all: files go in only through signed upload URLs from an Edge Function (Phase 3) and come out only through a logged 60-second viewer (Phase 4). The app holds only the project URL and the publishable key.

## One-time setup (needs your accounts)

### 1. Supabase projects

Create **dev** and **staging** projects; production comes in Phase 7. The region is an open decision: Supabase has no Pakistan region, and the nearest are Mumbai (`ap-south-1`) and Singapore. Then, for each project:

```
supabase link --project-ref <ref>
supabase db push
```

For dev and staging only, run `seed.sql` in the SQL editor to load the demo competitions.

### 2. Auth settings (Dashboard → Authentication)

- **Phone provider:** enable sign-ups and confirmations.
- **OTP:** length 6, expiry 300 seconds.
- **Email:** keep the Email provider enabled, because staff sign in with it. Turn off email confirmations for invited staff only if you need to. An outsider's self-created email account gets no profile and no role, so it can do nothing, and a daily job deletes it after a day.
- **Multi-factor:** enable TOTP.
- **Rate limits:** keep SMS sends low, for example 30 per hour to start. Raise the limit when usage needs it.
- **CAPTCHA:** turn on Cloudflare Turnstile in Phase 3, when the app sends tokens.

### 3. WhatsApp Business Platform (Meta)

1. Complete Meta Business verification, and add a WhatsApp Business Account with a sender number and an approved display name.
2. Create a message template in the **Authentication** category with a **Copy code** button, for example `comeeti_login_code` in English. Wait for approval.
3. Create a System User with the `whatsapp_business_messaging` permission, and generate a permanent access token for it.

### 4. Edge Functions and secrets

```
supabase functions deploy whatsapp-otp-hook --no-verify-jwt
supabase functions deploy identity-upload
supabase functions deploy identity-view
supabase functions deploy delete-account
supabase functions deploy admin-invite
supabase functions deploy purge-identity-files --no-verify-jwt

supabase secrets set WHATSAPP_ACCESS_TOKEN=... WHATSAPP_PHONE_NUMBER_ID=... WHATSAPP_TEMPLATE_NAME=comeeti_login_code
supabase secrets set CRON_SECRET=<long random string>
supabase secrets set CNIC_HASH_KEY=<at least 32 random characters>
supabase secrets set ADMIN_URL=https://<your dashboard address>
```

`CNIC_HASH_KEY` must stay the same for the life of the project. If it changes, the duplicate-CNIC check stops recognising earlier submissions. Use a different key per project (dev, staging, prod).

Optional secrets:

- `WHATSAPP_TEMPLATE_LANGUAGE`: defaults to `en`.
- `WHATSAPP_COPY_CODE_BUTTON=false`: set this if your template has no copy-code button.
- `WHATSAPP_GRAPH_VERSION`: defaults to `v23.0`. Use the version shown in your Meta app dashboard.

### 5. Turn on the hook

Go to Dashboard → Authentication → Hooks → **Send SMS**, choose HTTPS, and set the URL to `https://<ref>.supabase.co/functions/v1/whatsapp-otp-hook`. Generate the secret, then:

```
supabase secrets set SEND_SMS_HOOK_SECRETS='v1,whsec_...'
```

### 6. Vault secrets for the purge job (SQL editor)

```sql
select vault.create_secret('https://<ref>.supabase.co', 'project_url');
select vault.create_secret('<same value as CRON_SECRET>', 'cron_secret');
```

### 7. First admin

1. Invite the person by email from Dashboard → Authentication → Users.
2. After they sign in and enrol TOTP, grant the role in the SQL editor:

```sql
insert into public.staff_roles (user_id, role) values ('<user id>', 'admin');
```

### 8. The app

1. Copy `env/example.json` to `env/dev.json` and fill in the project URL and publishable key.
2. Run:

```
flutter run --flavor dev --dart-define-from-file=env/dev.json
```

### 9. Check delivery end to end

Sign in with a real test handset: the code must arrive on WhatsApp. The edge function logs show `sent ***1234` and never the code.

## Local development

```
supabase start                 # needs Docker
supabase test db               # pgTAP tests
cd supabase/functions && deno test
```

Locally, `config.toml` defines test numbers `+92 300 0000001` and `+92 300 0000002`, both with code `123456`. These are for local use only; never configure them on hosted projects.

## Known gaps (tracked for later phases)

- **Lockout after 5 wrong codes per number** (proposal section 6): Supabase Auth has no per-number lockout. Until a custom check is added, limits come from the 5-minute code expiry, the one-code-per-minute send limit, and Supabase's per-IP verification rate limit.
- **SMS fallback** when WhatsApp delivery fails: still an open decision.
- **Staff viewing of CNIC images:** `identity-view` (60-second signed URLs, logged) arrives with the admin dashboard in Phase 4.
- **CNIC capture:** the app uses the system camera with an on-screen card frame for the preview, plus blur, glare and size checks after capture. A live in-camera guide frame would need a custom camera screen.
