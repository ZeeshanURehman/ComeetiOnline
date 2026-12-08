# Zyvo — UI/UX and Flutter implementation report

Branch `restructure/prize-platform`, commit `d9fc08e` (8 Dec 2026).
Preview images: [`docs/zyvo-previews/`](zyvo-previews/).

## A. Summary

The app is rebranded to **Zyvo — "Expect Extraordinary."**. It now uses the approved light-only maroon, white and soft sage design system and the bundled Plus Jakarta Sans font. It opens with an animated 3D gift-unboxing splash.

These parts were redesigned:

- onboarding;
- sign-in, register and code entry;
- Home, competition cards and the featured banners;
- Results, Profile and Notifications.

These screens use the new theme but kept their earlier layouts:

- competition details;
- My Games;
- the setup screens;
- account status;
- support, legal, edit profile and delete account.

Sign-in still uses the WhatsApp one-time code. Package IDs, signing and backend identifiers did not change.

## B. Design system

| Token set | Where | Contents |
|---|---|---|
| Colours | `lib/core/theme/app_colors.dart` | Core: maroon `#8C3048`, white, sage `#DFEBE0`. Supporting: porcelain, blush, ink, inkSoft, success. Plus derived shades and the confetti pastels. |
| Typography | `lib/core/theme/app_typography.dart` | Plus Jakarta Sans 400–800, bundled as static files under the OFL licence (`assets/fonts/OFL.txt`). |
| Spacing, radius, shadows, durations, assets | `lib/core/theme/app_tokens.dart` | `AppSpacing`/`Spacing`, `AppRadius`, `AppShadows`, `AppDurations`, `AppAssets` |
| Theme | `lib/core/theme/app_theme.dart` | `AppTheme.light()` only. The dark theme was removed. |
| Shared widgets | `lib/core/widgets/` | `GiftBox` (3D renderer), `PrizeArt`, `ZyvoWordmark`/`ZyvoTagline`, `PressableScale`, `FadeSlideIn`, `FloatingY`, `Skeleton` |

## C. Splash report

**Native Android splash.** The old brown/dark screen came from `values-night/styles.xml`, which used `Theme.Black`. That file was removed. The launch theme is now white with the Zyvo mark centred. Android 12+ has its own `values-v31` splash theme: white background and the mark as the icon. There is also a new adaptive launcher icon.

**Animated splash** (`lib/features/startup/splash_screen.dart`). The gift box is a real-time 3D render, not an image or video. It uses perspective projection, shading, a hinged lid, the inside of the box, light, a floor shadow and the ribbon and bow.

| Stage | Time (full) | What happens |
|---|---|---|
| 1 Brand | 0–0.5 s | The native mark fades out. The wordmark, tagline and sage stage fade in, and the gift scales in. |
| 2 Rotation | 0.5–1.2 s | The gift turns about 100° with a gentle tilt and float. |
| 3 Unwrap | 1.2–1.8 s | The bow unties, and the ribbon slides off and fades. |
| 4 Reveal | 1.8–2.5 s | The lid swings open with a warm glow. Then come pastel paper confetti, sparkles, two mini gifts, a phone and headphones. |
| 5 Exit | 2.5–3.0 s | Particles fade, then the router continues. |

Behaviour:

- **First launch:** 3.0 s.
- **Returning users** (onboarding seen): the same story in 1.6 s.
- **Reduced motion:** a static final frame for 0.5 s.
- **Tap:** skips to the end.
- **Once per app launch.** The router keeps the splash until it finishes (`splashDoneProvider`). If the app later shows the splash route again while a session reloads, it shows a plain loader instead of replaying.
- **No extra waiting.** The animation runs while the session is being restored, so it adds no delay before the app can continue.
- **No suggestion of winning.** The copy and Semantics label say only "Zyvo. Expect Extraordinary. Loading."

Frames rendered by the test renderer: `docs/zyvo-previews/splash_sheet.jpg` and `splash_frames.gif`.

## D. Screens

| Screen | Change |
|---|---|
| Onboarding | Three pages: "Discover Zyvo", "Explore competitions", "How participation and results work". Each has a sage illustration panel with floating 3D art, plus maroon pill dots, Skip and Next. The last page has Create account and "I already have an account". |
| Sign in / Register / Verify | A shared `AuthScaffold`: sage brand panel with the floating gift, large maroon title and the form. Errors appear in a soft red box. WhatsApp OTP is unchanged. |
| Home | Header with avatar, "Welcome, {name}", the tagline and a notification bell with an unread badge. Then the demo banner and sage featured banners: prize art, value and "View details". The carousel moves only when swiped, with a page indicator. Then the filter chips, the competition cards and skeleton loading. Pull to refresh, plus empty and error states. |
| Competition card | White card with a 16:9 photo, or illustrative prize art on sage when there is no photo. Shows the prize, value, dates and an action pill. No participant counts or urgency cues. |
| Results | Card with a sage winner panel and the demo note. |
| Profile | Sage header. Separate status pills for "WhatsApp number" and "Identity (CNIC)" (Verified / Pending review / Not submitted / Not verified), with the note "checked separately". In demo builds a further line says identity checks use sample data. |
| Notifications | Rounded cards with a sage icon circle. Unread cards have a blush tint and dot. |
| Bottom nav | Four tabs: Home, My Games, Results, Profile. White bar, blush pill for the selected tab, maroon selected colour. Notifications open from Home. |
| State views | Empty and error views use a sage or blush icon bubble. Retry is an outlined button. |

## E. Feature matrix

| Feature | Status |
|---|---|
| Design system tokens, font, light theme | Implemented and tested (analyzer, golden, widget tests) |
| Native Android splash (white, Android 12+) | Implemented but not tested (no device or emulator here; resources only) |
| Launcher icon and app label "Zyvo" | Implemented but not tested on a device |
| Animated gift splash with full, short and reduced-motion modes | Implemented and tested (widget tests run the reduced-motion path; full timeline rendered to frames) |
| Splash plays once per launch (router gate) | Implemented and tested (`resolveRedirect` default plus app flow tests) |
| Onboarding redesign | Implemented and tested (app flow test) |
| Sign in / register / verify redesign, WhatsApp OTP | Implemented and tested |
| Home redesign, featured carousel, skeletons, pull to refresh | Implemented and tested (competition flow tests). Skeletons not specifically tested. |
| Competition details | Partially (new theme and placeholder art; layout unchanged; no shared Hero transition yet) |
| My Games | Partially (new theme and empty state; layout unchanged) |
| Results | Implemented and tested |
| Profile with separate phone and identity status | Implemented and tested (screen tests). The status mapping itself is not unit-tested. |
| Notifications | Implemented and tested |
| Setup screens, account status, support, legal, edit profile, delete | Partially (new theme only) |
| CNIC demo gating (sample card, no camera) | Implemented and tested (new widget test plus a number-format test) |
| Motion: press scale, fade-in, float, carousel indicator | Implemented and tested (reduced-motion paths). Full-motion behaviour seen only in renders. |
| Real-money, payments, wallet, winner selection | Not implemented (forbidden by the brief) |

## F. Constraints check

- **Package and signing:** the package `com.zee.comeetionline`, the Dart package name, signing, Supabase identifiers and flavours did not change. Only the display labels changed.
- **Identity:** no real identity collection in demo builds. `AppConfig.identityCollectionEnabled` defaults to false and turns on only with `--dart-define=ZYVO_IDENTITY_COLLECTION=true`, which needs approval. While it is off:
  - the CNIC number is a generated `00000-…` sample (no region uses `00000`);
  - the photos are a generated card marked "SAMPLE - NOT A REAL CNIC";
  - the camera is never opened.
- **Phone vs identity:** a verified phone number is not shown as verified identity. Profile lists the two separately.
- **No new services:** no new OTP service, no client-side code checking, no secrets in app code.
- **No made-up numbers:** the demo competitions had made-up participant counts (128, 342 and 511). They were removed. Cards show no counts. Details show only the server's real count (0 in demo).
- **No pressure tactics:** no countdown timers, flashing or scarcity wording.
- **No database changes:** this work touched no migrations.

## G. Testing evidence (run locally on Windows, Flutter 3.47.9)

| Command | Result |
|---|---|
| `flutter pub get` | OK |
| `dart format --set-exit-if-changed lib test` | OK (no changes) |
| `flutter analyze --fatal-infos` | No issues found |
| `flutter test --exclude-tags golden,preview` | 69 tests passed, including the regression guard and the 2 new CNIC demo tests |
| `flutter test --tags golden` (light theme sheet, regenerated) | Passed |
| `flutter test --tags preview` | Passed; wrote the screen and splash renders |
| `flutter build apk --debug` | **Not run locally.** Gradle cannot open its loopback connection on this machine (known since earlier phases). The APK is built by CI. See H. |

The screenshots come from Flutter's test renderer with the real fonts. They are **not device screenshots**. No device or emulator performance measurements were possible. The 60 FPS target is unverified.

## H. APK

CI job "Build Android (dev, debug)" now uploads `app-dev-debug.apk` as the artifact `zyvo-dev-debug-apk`. It is kept for 14 days and can be downloaded from the workflow run on the pull request. The APK exists only if that job succeeds for commit `d9fc08e`. Check the run before relying on it.

## I. Known issues and limitations

- **Images.** The gift box, prize objects and onboarding art are drawn in code: vector and 3D renders, not professionally made assets. Prize art is picked from keywords in the prize title, and a motorbike falls back to a gift.
- **References.** The storyboard and gift-animation reference images were never received. Everything follows the written brief.
- **Login methods.** Email, Google and Apple sign-in from the reference design were not built, because WhatsApp OTP is the approved method. The quick-action shortcuts were skipped because they repeat the bottom nav.
- **Untested surfaces.** The native splash and icons are untested on real Android 11 / 12+ devices.
- **Unused images.** The old onboarding images (`assets/images/onboard*.png`) are no longer used but are still bundled.
- **Text size.** Featured banner height grows with text size. Very large text sizes were not checked visually.

## J. Needs product owner decision

1. When to enable real identity collection (`ZYVO_IDENTITY_COLLECTION`), after privacy, legal and security approval.
2. Whether to commission professional 3D prize and gift assets to replace the drawn ones.
3. Whether to complete the remaining screen redesigns: details with a Hero transition, My Games, the setup flow and account status.
4. Whether to remove the unused old onboarding images.
