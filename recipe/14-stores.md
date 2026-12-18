# 14. Stores: Google Play and App Store

Store rules change. The facts below apply to November 2026: check the official page that day and
record the decision.

## Google Play: tracks

| Track | Purpose | Review |
| --- | --- | --- |
| **Internal test** | Up to 100 people, you and the team; arrives in minutes | Minimal |
| **Closed test** | Tester list; required before production for a new personal account | Yes |
| Open test | Anyone can join through the store | Yes |
| **Production** | Everyone, with staged rollout | Yes |

## Android distribution gate (in order)

1. **Production build** pointing to the production environment (check the project and package in
   the public config and on first boot). Play-managed signing; the Play key's SHA-256
   goes into Google login and `assetlinks.json`.
2. **targetSdk** at the minimum required by Play (check the final manifest), and native libraries
   aligned to **16 KB memory pages**, required for apps targeting Android 15 and up (current Expo and
   React Native already are; an old native library is the usual culprit: Android Studio's APK
   Analyzer flags it).
3. **Test the release binary**, not just dev: R8 (code shrinking) can break only the
   release.
4. **Package permissions**: list the AAB manifest before the first submission. A gallery library
   brought photo and video permissions that Play rejected; the library was removed and `android.blockedPermissions`
   removes permissions brought by libraries that the app does not use.
5. **Listing and compliance before the closed test**: text, 512 icon, feature graphic, screenshots of the
   real app with fictional data (keywords, screenshots that convert and what stores reject:
   `recipe/store-listing.md`), published privacy policy, terms,
   **account deletion web link**, Data Safety, content rating, "Contains ads".
6. **Account declarations** before the first submission: on a personal account that earns money,
   Play can show your address on the store page, and the EU trader status decides whether the app
   is distributed in the EU (`recipe/subscriptions.md`). Decide personal or organization account
   when you create it.
7. **Submission**: `eas submit -p android` or Play API with a service account. An unpublished app
   is a "draft": the API only accepts the version as a draft, and submission for review happens in the Console.
8. **Closed test** (personal account): **12 testers opted in continuously for 14 days**.
   Recruit 15 or more for a buffer. Start **as soon as the vertical slice produces a stable build**,
   alongside batches: it is the launch's critical path.
9. **Request production access** in the Console (questionnaire about the test; allow days for evaluation).
10. **Managed publishing on before sending production for review**: the approved release waits as
   "Ready to publish" and goes live with one click on the day you choose (on iOS, manual release
   does the same). Do not change the listing or countries while it waits: that is a new review.
11. **Staged rollout**: 5% → 20% → 50% → 100%, checking Crashlytics at each step.

## Data Safety: collection inventory

The manifest is not enough: the declaration covers what each SDK and the backend collect.

| Source | Typical collection |
| --- | --- |
| Auth | Email, name, ID, provider |
| Database and Storage | Everything the app saves, including third-party data (your user's customers) |
| Crashlytics/Sentry | Crash logs, diagnostics, installation ID |
| Analytics | App interactions, device or other IDs; purpose Analytics (`recipe/analytics.md`) |
| RevenueCat / Billing | Purchase history, user ID |
| App Check / Play Integrity | Device attestation |
| AdMob | See the SDK's own data disclosure page |

Build the Play and Apple tables from each SDK's official disclosure plus what the
code does. New SDK = updated table in the same commit.

## Legal text matches the code

Before publishing, check **every sentence** of the terms and privacy policy with `grep` in the app and
server. We found 3 false promises ("end all sessions" did not exist; retention period
not honored; ads described as "free tier only" without the rule in code) and 3 gaps (data the app
collected but the text did not mention). Terms and privacy policy: drafts for legal review.

## Store text is code

Listing text in a file with tests: each field's limit (Apple keywords count
**bytes**, "ô" takes 2), numbers checked against the domain, button names against translations.
It caught a keyword repeating the name (wasted bytes).

## App Store (iOS)

- **Apple Developer** account (annual), created by you.
- EAS build with **managed credentials** (certificate and provisioning through EAS, no Mac);
  `eas submit -p ios` with the App Store Connect API key stored outside the repo.
- **TestFlight** for internal and external testing; then App Store review.
- Google login also requires **Sign in with Apple** (guideline 4.8).
- **Account deletion inside the app** (5.1.1(v)), not just a web link.
- Privacy manifest and "App Privacy" with the same inventory as Data Safety.
- Paid apps agreement active before any purchase (stage 13). New in-app products go **attached to
  the first submission** that uses them, and the production server accepts sandbox purchases
  (reviewers buy in sandbox).
- **Reviewer package**: demo account with realistic data, notes explaining non-obvious features,
  purchases and any running A/B test, a short video when a flow depends on hardware or an external
  service; backend up during review. Check each review account the day before submitting: a
  courtesy plan that expired or an account with no data shows the reviewer an empty app.
- Do not pull a submission for a small improvement: pulling restarts review, and on Play changes
  sent during review can send the app to the back of the queue. Leave about 3 weeks between the first
  submission and an announced launch date.
- **Trademarks**: check third-party marks in name, subtitle, description, fonts and images (a famous
  word in the description has triggered legal notices), and register your own name and icon in the
  countries where you sell.
- iOS screens exist from stage 6 if you generated both platforms; the code is the same.

## Launch day on both stores

Both releases approved and waiting (managed publishing on Play, manual release on iOS):

1. Publish on Play first (it can take hours to show up), then release on iOS.
2. Turn off the public TestFlight link and remove external testers; remove Play license testers.
3. End test courtesies and plans, except the review accounts. Delete test accounts only from a
   list the owner approved, after a backup.
4. On real phones, open every store link the app and the site have: rate button, share or invite
   link, update notice, store badges. The iOS links only work once the app is live.

## Minimum site (almost required)

Privacy policy, terms, account deletion (with login), contact and a sales page.
Your own domain builds more trust during review. A static site (exported Next, Astro) on Firebase
Hosting or similar is enough.
