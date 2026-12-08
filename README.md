# Zyvo

**Expect Extraordinary.**

Zyvo is an Android app (Flutter) for a digital prize competition platform in Pakistan. Members sign in with a WhatsApp code, verify their identity, browse competitions, join them, and follow published results.

> **Demonstration phase.** Every competition, participant, result and identity document in the app is fictional demo data. There are no payments, wallets, paid participation, draws or real prizes. Production backend integration and all real-money functionality are deferred until the frontend is accepted and the business model has legal, provider and app store approval.

## Current status

| | |
|---|---|
| Milestone | **Frontend v0.1**, waiting for manual acceptance testing by the product owner and QA lead |
| App code | commit `d220666` on branch `restructure/prize-platform` |
| Pull request | [#1](https://github.com/ZeeshanURehman/ComeetiOnline/pull/1), **not merged**; `main` still holds the older app |
| CI | [run 48003154181](https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/48003154181): 6 of 6 jobs passed |
| Tests | 99 Flutter tests, plus database, Edge Function and admin dashboard suites |
| Report | [docs/ZYVO_DEVELOPMENT_REPORT.md](docs/ZYVO_DEVELOPMENT_REPORT.md) |
| Screen previews | [docs/zyvo-previews/](docs/zyvo-previews/) (open `index.html`) |

Nothing has been run on a phone or emulator yet. See [Current limitations](#current-limitations).

## Visual identity

- **Palette:** Maroon `#8C3048`, White `#FFFFFF`, Soft Sage `#DFEBE0`. Supporting: porcelain `#F7F8F5`, blush `#F5E8EC`, ink `#514047`, success `#39765B`.
- **Theme:** light only.
- **Typeface:** Plus Jakarta Sans, five static weights (400–800), bundled in `assets/fonts/` with its licence (`OFL.txt`, SIL Open Font License).
- **Wordmark:** lowercase "zyvo." in maroon.
- **Signature moment:** a 3-second gift-unboxing splash, drawn live by the app (`lib/core/widgets/gift_box.dart`).
- **Tokens:** `lib/core/theme/` (`app_colors.dart`, `app_typography.dart`, `app_tokens.dart`, `app_theme.dart`).

All product imagery is drawn in code and is temporary. See the report for the asset inventory.

## Technology

| Layer | What is used |
|---|---|
| App | Flutter 3.47.9 (Dart 3.13), `material_ui` |
| State | Riverpod 3 |
| Navigation | go_router (status-based redirects, four-tab shell) |
| Text | `lib/l10n/app_en.arb` with generated localisations |
| Demo data | On-device demonstration backend (`lib/data/demo/`), saved with `shared_preferences` |
| Future backend | Supabase (Postgres with row-level security, Edge Functions) in `supabase/`; **not used by the demonstration app** |
| Staff dashboard | Next.js 16 in `admin/` |
| CI | GitHub Actions (`.github/workflows/ci.yml`); manual release workflow in `release.yml` |

## Where things are

```
lib/
  app/        router, redirect rules, four-tab shell, MaterialApp
  core/       config, theme tokens, shared widgets (gift box, prize art, motion), formatters
  data/       repository interfaces, Supabase implementations, demo implementations
  features/   one folder per screen area (startup, onboarding, auth, registration,
              home, competitions, my_games, results, profile, notifications, support, legal, account)
  l10n/       app_en.arb (all user-facing text); gen/ is generated
test/         unit, widget, journey, golden and preview tests
tool/         regression_guard.dart; assets/ holds the icon, splash and preview scripts
assets/       fonts, success animation, images
android/      Android project, native splash and launcher icons
supabase/     database migrations, security tests and Edge Functions (see supabase/README.md)
admin/        staff dashboard (see admin/README.md)
docs/         development report, screen previews, security review, release checklist
```

Screens talk only to repository interfaces through Riverpod providers. `lib/main.dart` chooses the implementations in one place, so real services can replace the demo ones later without changing any screen.

## Local setup

You need Flutter 3.47.9 on the stable channel, and for Android builds JDK 17 and the Android SDK.

```
git clone https://github.com/ZeeshanURehman/ComeetiOnline.git
cd ComeetiOnline
git checkout restructure/prize-platform
flutter pub get
```

`flutter pub get` also generates the localisation code in `lib/l10n/gen/`. The Gradle wrapper files are not in the repository; Flutter recreates them on the first Android build.

## Run

```
flutter run --flavor dev
```

With no extra settings the app runs in offline demonstration mode. Flavours are `dev`, `staging` and `prod` (Android). The demo sign-in works only in `dev` builds.

## Build the Android APK

```
flutter build apk --flavor dev --debug
```

The APK is written to `build/app/outputs/flutter-apk/app-dev-debug.apk`. It installs as "Zyvo Dev" (`com.zee.comeetionline.dev`).

CI builds the same APK on every push and uploads it as the artifact **`zyvo-dev-debug-apk`** (kept 14 days). To download it, open the run on the pull request's Checks tab and scroll to Artifacts. The Frontend v0.1 APK is [here](https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/48003154181/artifacts/16143260398) (needs a GitHub login).

Release builds are signed with `android/key.properties` (never committed). Without that file they are signed with the debug key and must not be uploaded to Play.

## Offline demonstration mode

Builds without `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` use the demonstration backend for everything:

- Nothing connects to Supabase or any other service. An automated test runs the first-time journey with every network connection refused.
- No WhatsApp message is sent. The code is always `123456`, and the screen says so.
- The demo account, its entries and its read notifications are saved on the device, so they survive a restart. Logging out and signing in with the same number restores the account. Deleting the account wipes it.
- Identity checks use generated sample data only: a `00000-…` number and cards marked "SAMPLE - NOT A REAL CNIC". The camera is never offered for the CNIC.

### Demonstration login

**Quick route**

1. Choose **I already have an account**.
2. Under Developer preview, tap **Continue as approved demo user**.

**Full first-time journey**

1. Choose **Create account**. Enter any name and any Pakistani mobile number, for example 0300 1234567.
2. Enter the code **123456**.
3. Tap **Use a sample picture (demo)**, then go through the sample CNIC steps.
4. On "Verification in progress", tap **Approve sample review (demo)**.

### Identity collection is locked

Collecting real CNIC numbers or photos is not approved. It needs three things together: the constant `AppConfig.identityCollectionApproved` changed in a reviewed code change, the build flag `ZYVO_IDENTITY_COLLECTION=true`, and a production backend. The flag alone does nothing. Do not change this without the product owner's approval.

## Testing

Run the same checks as CI:

```
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --fatal-infos --fatal-warnings
dart run tool/regression_guard.dart
flutter test --exclude-tags golden,preview
```

Other test groups:

| Command | What it does |
|---|---|
| `flutter test --tags golden` | Compares the theme sheet with `test/goldens/theme_light.png`. Add `--update-goldens` after an intended theme change. |
| `flutter test --tags preview` | Renders every screen, the splash frames and the illustrations to `build/previews/`. |
| `python tool/assets/build_previews.py` | Turns those renders into the committed set in `docs/zyvo-previews/` (needs Pillow). |

The journey tests in `test/demo_journeys_test.dart` cover first launch to Home, restart and restore, joining a competition, results, profile, notifications and logout, all offline.

To regenerate the launcher icons or the native splash wordmark from the bundled font, use `tool/assets/make_launcher_icons.py` and `tool/assets/make_splash_wordmark.py`.

## Backend (deferred)

`supabase/` and `admin/` hold the backend and staff dashboard built in earlier phases. They are kept and tested in CI, but the demonstration app does not use them. To run the app against a Supabase project, copy `env/example.json` to `env/dev.json` (gitignored), fill in the project URL and publishable key, and run:

```
flutter run --flavor dev --dart-define-from-file=env/dev.json
```

Only the public project URL and publishable key belong in the app. The service-role key must never be in the app or in this repository. Setup is in [supabase/README.md](supabase/README.md).

## Current limitations

- Nothing has been installed or run on a phone or emulator. Animation smoothness, the native splash hand-over and the launcher icon are unverified on a device.
- All product imagery is drawn in code. It is illustrative, not studio photography or 3D renders. A prize with no artwork shows the gift box.
- The splash has not been compared with the Signature Gift Animation Storyboard, which was never received.
- The screen previews are Flutter test-renderer images, not device screenshots.
- The approved UI/UX storyboard image is not stored in this repository.
- iOS has no flavour schemes; only Android is in scope.
- The privacy policy and terms are drafts awaiting legal review.

## Roadmap (frontend first)

1. **Frontend v0.1 acceptance (now).** Product owner and QA lead install the APK and test the journeys on a device.
2. **Frontend refinements** from acceptance feedback, including the gift animation comparison and commissioned product artwork if approved.
3. **Product decisions.** Eight are listed in the development report with options and recommendations.
4. **Backend integration (deferred).** Connect the existing repository interfaces to approved production services. Requires separate approval.
5. **Identity verification for real users (deferred).** Requires privacy, legal and security approval and a secure backend.
6. **Real prizes and any real-money functionality (deferred).** Not designed, not built, and not to be activated without legal, provider and app store approval.
