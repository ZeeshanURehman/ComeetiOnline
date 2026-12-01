# Store listing and data disclosures (draft for review)

Draft text for Google Play and the App Store. **Counsel and the business must review it before submission.** Every competition is demonstration data, so the listing must not promise prizes.

## Listing

- **Name:** ComeetiOnline (the name and logo are still an open decision)
- **Short description (80):** Browse demo prize competitions. Verified members only. No real prizes yet.
- **Full description:**

  > ComeetiOnline is a prize competition app for Pakistan, currently in a demonstration phase. All competitions and results shown are demo data: no real prizes are offered and no money is collected.
  >
  > Members verify their WhatsApp number and CNIC so that everyone taking part is a real, eligible person with one account. Browse competitions, join for free, follow your entries in My Games and see published results.
  >
  > Your CNIC photos are seen only by trained verification staff, every view is recorded, and the photos are deleted after the review period. You can delete your account at any time in the app or on our website.

- **Category:** Entertainment (not Casino; no real-money gaming)
- **Content rating questionnaire:** no gambling, no real-money prizes during demo, no user-to-user chat.

## Google Play: Data safety

| Data type | Collected | Shared | Purpose | Optional |
|---|---|---|---|---|
| Name | Yes | No | Account management, fraud prevention | No |
| Phone number | Yes | No | Account management (sign-in), fraud prevention | No |
| Photos (profile picture) | Yes | No | Account management | No |
| Government ID: CNIC images, CNIC number (as a coded reference and last 4 digits), date of birth | Yes | No | Fraud prevention, security, compliance (identity and age verification) | No |
| App interactions (entries) | Yes | No | App functionality | No |

- **Encrypted in transit:** yes (HTTPS/TLS).
- **Users can ask for data to be deleted:** yes, in the app (Profile, then Delete account) and on the web at `https://<dashboard-domain>/delete-account`.
- **Not sold, not used for advertising, no third-party analytics SDKs.**
- **Retention:** CNIC images are deleted 30 days after the review decision (the period is still to be confirmed by counsel).

## App Store: App Privacy

- **Data linked to you:** Contact Info (name, phone number), User Content (photos), Identifiers (user ID), Sensitive Info (government ID). Purposes: App Functionality and Fraud Prevention/Security.
- **Tracking:** none.
- **Account deletion:** available in the app (App Store Review Guideline 5.1.1(v)).
- **Contests (Guideline 5.3):** the official rules and the sponsor's statement must be in the app. Apple must not be named as a sponsor. During the demo phase, the listing and the rules must say clearly that no real prizes are awarded.

## Review access

Reviewers need to sign in without a real WhatsApp number. Use a **review-only test number with a fixed code**, configured only on the review build's Supabase project (Auth > Phone > test OTP), and give it in the review notes. Remove it after review. Never configure test numbers on the production project.
