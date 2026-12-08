# Zyvo Frontend v0.1 — development report for acceptance testing

Branch `restructure/prize-platform`. Pull request not merged. App code: commit `d220666`; later commits change documents only.
Status: **stopped at the user acceptance testing milestone.** CI and APK: section 9. Previews: [`docs/zyvo-previews/index.html`](zyvo-previews/index.html).

## 1. Summary

- Every screen has now had its own redesign, not just the shared theme.
- The whole app runs offline on a demonstration backend, and journeys A–E pass as automated tests.
- Real identity collection is locked off in code.
- The test suite grew from 69 to 99 tests, all passing.

**References received.** Only one of the two references has reached me: the Master UI/UX Storyboard. It was not attached to the chat; I found it in the Downloads folder (`a_clean_ui_concept_mockup_collage_on_a_soft_off_wh.png`).

**Outstanding: gift animation comparison.** The Signature Gift Animation Storyboard has still not arrived. It was not attached to the latest message, and after you chose to save it, no new image appeared in Downloads, Pictures, Desktop or the project folder. The frame-by-frame comparison and any resulting corrections are therefore **not done**. The splash follows the master storyboard's splash frame and the written brief. To finish this item, save the storyboard image into the project folder or Downloads and say so.

## 2. Visual gap analysis against the master storyboard

| Area | Storyboard | Before (phase 1) | Now |
|---|---|---|---|
| Logo | "zyvo." with a maroon full stop, maroon tagline | "zyvo" with a sage dot, grey tagline | Matches. Native splash images regenerated from the same lettering. |
| Colour | White base, maroon actions and waves, sage as soft panels | Sage used heavily (stage disc, panels) | White base. Maroon waves and buttons. Sage only on product panels. |
| Splash | Wordmark top, ribboned gift in an orbit ring, layered maroon waves below | Gift on a sage disc, no ring, no waves | Matches the composition. |
| Onboarding | Left-aligned maroon title, art on soft shapes, Next pill with arrow | Centred text, art in a boxed panel | Matches. Art is headphones + phone + gift. |
| Login | Centred wordmark, sage wave, Log in / Sign up pill toggle | Sage panel header, no toggle | Matches the layout. Fields differ on purpose (see below). |
| Home | "Hello, name 👋", bell in a circle, sage featured banner with product in a ring, pill CTA, two-column tiles, floating nav | Welcome line, full-width list cards, flat nav | Matches. Shortcuts row left out on purpose. |
| Details | Centred title, product on a podium, three stat tiles, pinned pill CTA, "About" | Photo box, list of facts, button at the end of the page | Matches. |
| Buttons | Full pills | 14 px rounded rectangles | Pills everywhere. |
| Inputs | White with a thin outline and leading icon | Grey filled | White outlined. |
| Cards | White, soft shadow, 20 px corners | Bordered cards | Soft-shadow cards. |
| Navigation | Floating white bar; selected tab on a blush tile; home, gamepad, trophy, person | Edge-to-edge bar | Matches. |
| Product art | Photoreal 3D renders | Flat vector shapes | Redrawn with studio shading. **Still illustrations, not renders.** See section 6. |

**Storyboard items not built, on purpose.** They conflict with approved requirements. Each is a product decision, not an oversight:

- Email and password fields, "Forgot password?", Google and Apple sign-in. WhatsApp code remains the only sign-in.
- "Ends in 2d 14h" countdowns. Tiles show the closing date instead ("Closes 20 Dec").
- "Participants 3,842" and "Winners 10". Details show the real participant count (0 or 1 in the demo). No winners figure is invented.
- "Win the Latest Smartphone" and "Join Now" on the banner. The banner shows the prize name and "View details"; joining happens on the details page after reading the rules.
- The shortcut row (All Games, Categories, My Games, Results). It duplicates the bottom tabs, and Categories is not an approved feature.
- The favourite (heart) button. Not an approved feature.

## 3. Signature gift animation

The real-time 3D renderer is kept (`lib/core/widgets/gift_box.dart`); no engine or external asset was added. Changes:

- **Box:** soft top-to-bottom shading on each face, a bright edge highlight, and a two-layer contact shadow.
- **Ribbon and bow:** satin sheen across the ribbon; fuller bow loops with inner folds and highlights; flat notched tails that fall away as it unties.
- **Lid:** lifts and tilts above the box, with warm light rising from inside.
- **Around the gift:** an orbit ring, pastel paper confetti, twinkling glitter, sparkles, two mini gifts, a maroon phone and headphones.
- **Brand area:** nothing is drawn over the wordmark or tagline. A test checks every floating object against the brand area.

Timeline (first launch, 3.0 s):

1. 0–0.5 s: wordmark glides up from where the native splash drew it; tagline and waves appear.
2. 0.5–1.2 s: the gift turns.
3. 1.2–1.8 s: the ribbon unties.
4. 1.8–2.5 s: the lid lifts; light, confetti and objects appear.
5. 2.5–3.0 s: fade and continue.

**Limitations.** The gift is a shaded cuboid model with a painted bow. It is not a photoreal render with soft-body ribbon physics. The target reference for the animation was not available. Frame rate on a device is unmeasured.

Evidence: `splash_frames.gif`, `splash_sheet.jpg`, `gift_states.jpg` (Flutter test-renderer frames of the real animation).

## 4. Startup routing and performance

| Requirement | Status |
|---|---|
| Initialisation runs alongside the animation | Yes. The session is restored while the splash plays. Only preferences load before the first frame. |
| No blocking delay | The splash is the only wait. If the session takes longer, a small progress indicator appears after 0.4 s. |
| Returning users | 1.6 s version (tested). |
| Tap to skip | Works. **A defect was fixed:** skipping never reported completion, which would have left the app on the splash. Now tested. |
| Reduced motion | Still frame for 0.5 s (tested). |
| Skipping cannot bypass sign-in | The splash only marks itself played. The router then applies every rule: onboarding, sign-in, account status (tested). |
| Once per launch | Yes. A later visit to the splash route shows a plain loader (tested). |
| Native and Flutter splash consistent | Both are white with the same "zyvo." wordmark, which the Flutter splash picks up in the centre. **Not verified on a device.** Android 12+ draws the mark at a slightly different size (160 dp vs 136 dp wide). |

## 5. Screens redesigned in this phase

| Screen | What changed |
|---|---|
| Competition details | Sage hero with the prize on a podium in an orbit ring. Three stat tiles. "Your entry" card. About, eligibility and rules cards. Result panel for finished competitions. Action pinned at the bottom. |
| Join sheet / success dialog | Prize summary, demo notice, "Join competition" / "Not now". Success shows the reference and "Done" / "View My Games". |
| My Games | Sage summary ("1 competition joined"), entry cards with art, status, reference and date. Empty state with "Browse competitions". |
| Setup scaffold | Three-part progress (Details, Photo, Identity) with "Step n of 3". |
| Your details | Illustrated heading, outlined fields, terms link. |
| Profile picture | Ringed avatar frame with camera badge. Demo-only "Use a sample picture". |
| Identity steps | Demo notice on every step. Consent card with icon points. Read-only sample number. Sample card capture. Review card. |
| Account status | Wordmark, haloed status illustration per state (pending, verified, rejected, suspended). Demo-only "Approve sample review". |
| Edit Profile | Avatar frame, change-photo card, locked name with explanation. |
| Support | Sage intro, FAQ card, contact form card, request cards with status pills. Request thread with chat bubbles and a send button. |
| Legal | Sage header with draft notice, text in a reading card. |
| Delete Account | Warning illustration, what is removed, what is kept, confirmation, code card, red final button, "Not now". |
| Home | Storyboard greeting and bell, featured banner, two-column tiles, placeholder tiles while loading, floating nav. |
| Results | Shadow cards with a sage winner panel. Opens result details. |
| Sign in / Sign up / Code | Centred brand, sage wave, toggle, code illustration. |
| Onboarding | Storyboard layout. |

Also changed: empty, loading and error states. A reduced-motion defect was fixed too: the success tick was blank, and is now a still tick.

## 6. Product imagery inventory

All imagery is drawn in code. **None of it is studio-quality product photography or a 3D render.** Everything below is temporary and should be replaced by commissioned assets.

| Asset | Where used | State |
|---|---|---|
| Gift box (3D model) | Splash, onboarding, My Games, fallback prize | Shaded 3D model. Temporary. |
| Phone (maroon, camera module) | Splash, onboarding, tiles, details | Illustration with gradients and highlights. Temporary. |
| Headphones (maroon) | Splash, onboarding, tiles | Illustration. Temporary. |
| Smartwatch | Onboarding, tiles | Illustration. Temporary. |
| TV, laptop | Tiles, details, results | Simpler illustrations. Temporary. Lowest quality of the set. |
| Motorbike and any other prize | Tiles, details | **No artwork.** Falls back to the gift box. |
| Podium, orbit ring, waves | Details, banner, splash | Decorative. Can stay. |
| Sample CNIC card, sample avatar | Demo identity and profile | Generated and labelled as samples. Intended to stay for demos. |
| Success tick | Join confirmation | Existing Lottie animation. |

When a competition has real photos, the app shows the photos instead of the illustration.

## 7. Demonstration mode and backend isolation

**Audit of external dependencies.**

| Feature | Production implementation | Demonstration implementation |
|---|---|---|
| App start | `Supabase.initialize`, only when `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are compiled in | Nothing. Preferences only. |
| Session | `SupabaseSessionRepository` | `DemoBackend` |
| WhatsApp code | `SupabasePhoneAuthRepository` (server hook sends the message) | `DemoBackend`. No message sent. Code is always 123456, shown on screen as "Demo build". |
| Registration, profile picture | `SupabaseRegistrationRepository` | `DemoBackend` |
| Identity upload | `identity-upload` function, now behind `IdentityLockedRegistrationRepository` | `DemoBackend` with sample data only |
| Competitions, participation, My Games, results, notifications | `SupabaseCompetitionRepository` | `DemoContent` |
| Support | `SupabaseSupportRepository` | `DemoContent` |
| Account deletion | `SupabaseAccountRepository` | `DemoBackend` |
| Fonts, icons, animation | Bundled | Bundled |

Screens only talk to repository interfaces through Riverpod providers. `main()` swaps the implementations in one place, so real services can replace the mocks without touching the presentation layer. No backend code, migration or function changed in this phase.

**Verification.**

- The CI APK is built with no Supabase settings, so it never initialises Supabase.
- Journey A runs with every HTTP connection refused and counted. The count is 0.

**New in this phase.**

- Demo state is saved on the device: a fictional account, its entries and its read notifications. A restart restores it.
- After logout, signing in with the same number restores the account.
- Deleting the account wipes it.

**Demonstration login.**

1. Install the dev debug APK (app name "Zyvo Dev").
2. Quick route: on Sign in, under "Developer preview", tap **Continue as approved demo user**.
3. Full route: Sign up with any name and any Pakistani mobile number (for example 0300 1234567). The code is **123456**.
4. Use **Use a sample picture (demo)**, then the sample CNIC steps.
5. On "Verification in progress", tap **Approve sample review (demo)**.

No real message is sent, and nothing leaves the device.

## 8. Identity document safety

- `AppConfig.identityCollectionApproved` is a constant set to `false`.
- Real collection needs three things together: that constant changed in a reviewed code change, the build flag `ZYVO_IDENTITY_COLLECTION=true`, and a production backend. The flag alone does nothing (tested for all eight combinations).
- In the demonstration app the CNIC number is a read-only generated `00000-…` sample. The photos are generated cards marked "SAMPLE - NOT A REAL CNIC". The camera is never offered (tested).
- In a build with a production backend, CNIC submission is refused inside the app before any network call (tested).
- Nothing identity-related is logged.

## 9. CI and APK

| Commit | Run | Result |
|---|---|---|
| `d9fc08e` | [47995591340](https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/47995591340) | Cancelled automatically when `dbdc525` was pushed 2 minutes later. Not a failure. |
| `dbdc525` | [47995714636](https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/47995714636) | Success, 6 of 6 jobs. APK artifact produced (phase 1 code). |
| `d220666` | [48003154181](https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/48003154181) | **Success, 6 of 6 jobs.** APK artifact produced. This is the v0.1 app. |
| Later commits | none | Documents only, marked `[skip ci]`. They change no app code, so they have no run of their own. |

Jobs in run 48003154181, all successful:

| Job | Result |
|---|---|
| Analyze, guard and test (static analysis and the 99 Flutter tests) | Success |
| Build Android (dev, debug) | Success |
| Database (migrations, security tests) | Success |
| Edge Functions | Success |
| Admin dashboard (lint, types, unit tests, build) | Success |
| Admin dashboard end-to-end | Success |

**Zyvo Frontend v0.1 APK**

- Artifact: `zyvo-dev-debug-apk`, 96,818,247 bytes (about 97 MB) as stored by GitHub. The APK inside was not measured separately.
- File inside: `app-dev-debug.apk`. Build variant: `devDebug`. Package: `com.zee.comeetionline.dev`. App name: "Zyvo Dev". Commit: `d220666`.
- Download: <https://github.com/ZeeshanURehman/ComeetiOnline/actions/runs/48003154181/artifacts/16143260398>. It needs a GitHub login with access to the repository. GitHub keeps it for 14 days from the build (8 December 2026).
- Install: unzip the download, copy `app-dev-debug.apk` to an Android phone, and install it (allow installing from unknown sources).

The APK cannot be built on this machine (Gradle fails to start locally), so CI is the only source. PR Auto-fix was not enabled.

## 10. Test results (local, Flutter 3.47.9)

| Command | Result |
|---|---|
| `dart format --set-exit-if-changed lib test` | No changes needed |
| `dart run tool/regression_guard.dart` | No removed features found |
| `flutter analyze --fatal-infos` | No issues found |
| `flutter test --exclude-tags golden,preview` | **99 passed** (69 before; 30 new) |
| `flutter test --tags golden` | Passed (regenerated) |
| `flutter test --tags preview` | Passed; wrote 34 screen previews, splash frames, prize and sample images |

New coverage:

| Area | Tests |
|---|---|
| Journey A (first-time user, fully offline, network refused) | 1 |
| Journey B (restart restores the account and entries) | 1 |
| Journey C (join, confirmation, My Games, Home in sync; declining creates nothing) | 2 |
| Journey D (results, result details, back, Home) | 1 |
| Journey E (separate statuses, edit picture, notifications, logout, sign in again) | 1 |
| Demo storage (restart, logout, wrong code, delete, corrupt data, non-dev builds) | 5 |
| Identity lock (approval logic, production refusal, no camera in demo) | 3 |
| Loading, error with Retry, missing competition | 2 |
| Android back (code screen, CNIC steps, details) | 2 |
| Small screen 320 × 568 and text 30% larger, every screen | 2 |
| Splash (3.0 s, 1.6 s, skip, reduced motion, no replay, brand area clear) | 6 |
| Startup routing (cannot bypass sign-in; three launch outcomes) | 3 |
| Demonstration build has no backend configured | 1 |

Existing tests already covered registration validation, wrong code, sample CNIC and photo checks.

**Defects found by the new tests and fixed:**

1. Tap-to-skip left the app on the splash.
2. A failed load showed endless placeholders instead of the error screen: the state library retried silently. Automatic retry is now off, so Retry appears at once.
3. The success tick was blank with reduced motion.
4. Form fields below the fold were not built until scrolled to; forms now keep every field built.

## 11. Visual evidence

All images are **Flutter test-renderer previews**: the real widgets and bundled font, drawn by `flutter test`. There are **no emulator screenshots and no physical device screenshots**; neither is available in this environment. The design reference is the storyboard image in your Downloads folder; it is not copied into the repository.

Screen inventory (`docs/zyvo-previews/screen_NN_*.jpg`):

| No. | Screen | No. | Screen |
|---|---|---|---|
| 01–03 | Onboarding 1–3 | 20–21 | Home (open, upcoming) |
| 04 | Sign in | 22 | Competition details |
| 05 | Sign up | 23 | Join sheet |
| 06 | Enter code | 24 | Join success |
| 07 | Your details | 25 | Details after joining |
| 08–09 | Profile picture (empty, sample) | 26 | Result details |
| 10 | Identity consent | 27 | My Games |
| 11 | Sample CNIC number | 28 | Results |
| 12 | Sample card capture | 29 | Profile |
| 13 | Identity review | 30 | Edit profile |
| 14 | Status: pending (demo approve) | 31–33 | Support, requests, request thread |
| 15 | Status: rejected | 34 | Privacy policy |
| 16 | Status: suspended | 35 | Delete account |
| 40 | My Games (empty) | 36 | Notifications |

Other files: `splash_frames.gif`, `splash_sheet.jpg`, `gift_states.jpg`, `prizes.jpg`, `sample_cnic_front.jpg`, `sample_cnic_back.jpg`, `sample_avatar.jpg`.

All of these are gathered on one page: [`docs/zyvo-previews/index.html`](zyvo-previews/index.html), also published as a private page (link in the hand-over message).

Renderer limitations visible in the previews:

- Photos and the sample images do not decode in the test renderer, so avatars and CNIC thumbnails appear empty. The sample images are exported separately.
- The wave emoji in the Home greeting shows as a small box. On Android it uses the system emoji.

## 12. Known issues and limitations

- Nothing has run on an emulator or phone. Animation smoothness, the 60 FPS target, the native splash hand-over and the launcher icon are unverified on a device.
- Product imagery is illustrative (section 6).
- The gift animation storyboard was not received, so the frame-by-frame splash comparison is outstanding (section 1).
- The offline journeys are verified by automated tests, not by hand on a phone. The CI-built APK itself has not been installed or opened by anyone yet.
- The demo backend allows sign-in only in dev-flavour builds. A staging or production build without a backend refuses sign-in by design.
- The profile picture step still offers the camera and gallery. This is a profile photo, not an identity document; the demo also offers a sample picture.
- Tile height leaves some empty space at normal text size, so that it does not overflow at large text sizes.
- Old onboarding images (`assets/images/onboard*.png`) are unused but still bundled.

## 13. Pending product owner decisions

| # | Decision | Options | Recommendation | Technical implication | Blocks frontend? |
|---|---|---|---|---|---|
| 1 | When to enable real identity collection | (a) Keep locked. (b) Enable after privacy, legal and security approval. | (a) for now. | Enabling needs the code constant changed, the build flag and a production backend. | No |
| 2 | Professional product and gift assets | (a) Keep code-drawn art. (b) Commission 3D renders or photos. (c) Commission a Lottie/Rive gift animation. | (b), plus (c) if the animation storyboard cannot be matched in code. | Assets drop into the existing art slots. A commissioned animation would replace the renderer. Licences must be clear. | No, but it limits the "premium" quality. |
| 3 | Remaining screen redesigns | Was open after phase 1. | **Done in this phase.** | — | Closed |
| 4 | Remove unused old onboarding images | (a) Remove. (b) Keep. | (a). | Slightly smaller APK. | No |
| 5 | Storyboard sign-in methods (email/password, Google, Apple) | (a) Stay WhatsApp-only. (b) Add methods. | (a) unless requirements change. | (b) needs backend and provider work that is out of scope for this phase. | No |
| 6 | Storyboard metrics and countdowns | (a) Keep dates and real counts. (b) Show countdowns and totals. | (a). It follows the "no artificial urgency, no fabricated metrics" rule. | (b) needs a rule change. | No |
| 7 | Home shortcuts, Categories, favourites | (a) Leave out. (b) Add as new features. | (a). | (b) is new business functionality. | No |
| 8 | Wave emoji in the greeting | (a) Keep. (b) Remove. | (a). | Uses the phone's emoji font. | No |

## 14. Acceptance gate

Development has stopped at the user acceptance testing milestone. The pull request has not been merged. No backend work, new functionality or further redesign was started. PR Auto-fix is off. Acceptance waits on the product owner and QA lead installing the v0.1 APK and testing the journeys on a device.

One item from the latest instructions is open: the gift animation storyboard comparison (section 1).
