# Measure: crashes, product analytics and acquisition

Measurement is planned in the PRD, wired in the foundation and read every week. Without a plan,
an app ends up with 60 random events, none answering "where do people give up?".

Facts on limits, thresholds and free tiers were checked on official pages in November 2026.
Check again before relying on them.

## Three layers, three questions

| Layer | Question | Default tool | When |
| --- | --- | --- | --- |
| Stability | Does the app crash or freeze on someone's phone? | Crashlytics + Android vitals + Xcode Organizer | From the 1st build |
| Product | Do people reach the first valuable action, and come back? | Google Analytics for Firebase | From the 1st build, events from the plan only |
| Acquisition | Where did the people who install come from? | Play Console and App Store Connect sources; campaign links | At launch; an attribution provider only with paid traffic |

Revenue has its own source of truth: the stores and RevenueCat (stage 13). Analytics revenue
events are directional; never compute LTV from client events.

## Where it fits in the recipe

| Stage | Measurement work |
| --- | --- |
| 2 PRDs | Each journey names its success event and its drop-off point; the event plan is born (`templates/event-plan.md`) |
| 3 Technical review | Consent model per country; which SDKs collect what (feeds Data Safety) |
| 8 Foundation | One typed `track()` module; collection off in dev; consent defaults; Crashlytics with account ID only |
| 10 Tests | Unit test on `track()` names; a pass in DebugView for the batch's events |
| 13 Monetization | Paywall and purchase events; revenue truth stays in RevenueCat |
| 14 Stores | Data Safety and App Privacy declare analytics and crash data; campaign links created |
| 15 After launch | Weekly review; experiments only with enough traffic |

## The event plan

Small and deliberate: one list per app in `docs/analytics/event-plan.md`, reviewed with the PRDs.
Most non-game apps need **12 to 20 events**; measuring what matters is not measuring everything.

**Every app has these** (rename to fit, keep the meaning):

| Event | When | Key parameters |
| --- | --- | --- |
| `first_open` | Automatic | |
| `sign_up` | Account created | `method` |
| `onboarding_complete` | Last onboarding step | `steps_skipped` |
| `activation` | **First valuable action** (defined per app: first habit saved, first report sent) | `journey` |
| `<core_action>` | The action that delivers the app's value, each time | `screen` |
| `paywall_view` | Paywall shown | `trigger`, `variant` |
| `trial_start`, `purchase` | Confirmed by the store or RevenueCat, not on button tap | `plan`, `period` |
| `share` / `invite` | Sharing or referral | `channel` |
| `purchase_failed` | Store purchase started but not completed (user cancel is not a failure) | `code`, `plan` |
| `locked_feature_tap` | Free user touched a paid feature | `feature` |
| `error_shown` | A message the user saw | `code`, `screen` |
| `limit_reached` | Free plan limit hit | `limit` |

**Naming and limits** (Google Analytics for Firebase):
- `snake_case`, verb or noun + object, up to 40 characters; `firebase_`, `google_` and `ga_` are reserved.
- Up to 500 distinct event names per app, 25 parameters per event, parameter values up to 100
  characters; 25 user properties (name 24, value 36 characters). Automatic events do not count.
- Parameters carry IDs from the recipe: `screen` = `S07`, `journey` = `J02`. Reports then
  match PRDs, tests and images.

**Never in an event or user property**: email, name, phone, free text typed by the user,
precise location, or anything that identifies a person. User ID = the random account ID.

**One door for events**: a `track()` module whose event names and parameters are a TypeScript
union generated from (or kept beside) the plan. Screens never call the SDK directly, so a typo
fails typecheck, and adding PostHog or Amplitude later is one file.

### Flow events: where do people give up?

Optional, for apps with many forms or an admin area. Instead of one event per button, five event
names and the flow as a parameter, named as in the action catalog (`recipe/e2e-at-scale.md`,
section 8). A new flow then needs no new event and no new report.

| Event | When | Parameters besides `flow` |
| --- | --- | --- |
| `flow_start` | Screen or dialog opened | |
| `flow_step` | Moved inside a multi-step flow (onboarding, guided tour) | `step` (fixed name or number) |
| `flow_done` | The server accepted it | `seconds`, `wait_ms` |
| `flow_error` | The server refused it | `status`, `code` |
| `flow_abandoned` | Closed or left without finishing | `seconds`, `errors`, `step` |

- **Count on the answer, not on the tap**, and wait about 1.5 s before counting an abandonment:
  many flows navigate away as they succeed.
- **Allow-list the parameters** in the one module that talks to the SDK. Routes go with `:id` in
  place of the real one. A test asserts that nothing typed by the person leaves.
- **An app killed by the system may never send `flow_abandoned`**: show starts next to completions.
- First thing to read each week: flows with the highest `flow_error`, then the highest share abandoned.

## Definitions to write down (per app, in the plan)

- **Active user**: what counts (opened the app, or did the core action).
- **Activation**: two milestones, each with a time window: time to first value (first session) and
  time to core value (the core action repeated on different days). Validate the choice: people who
  did it must retain clearly better than people who did not; finishing onboarding is not activation.
- **Retention Dn**: share of a day-0 install cohort that opens the app on day N. Read D1, D7, D30
  by cohort and by source, never as one blended number.
- **Stickiness**: DAU / MAU (2,000 / 8,000 = 25%).
- **Churn**: for subscriptions, cancellations; for free use, no core action for X days.
- **Revenue per cohort, not one LTV number**: what each paying user actually paid by D7, D30, D90,
  D365, and the payback time with paid traffic. The classic ARPU × margin / churn assumes constant
  churn, but the curve flattens after year one; and LTV : CAC hides when the money comes back.
  Details for subscriptions: `recipe/subscriptions.md`.

Compare the app with itself (before and after a batch, cohort against cohort). Vendor
"benchmarks" rarely show their method.

## Consent and privacy

- **Collection off until allowed** where consent is required (EEA, UK; LGPD and others: decide in
  stage 3 and record a D##). React Native Firebase: `analytics_auto_collection_enabled: false` in
  `firebase.json`, then `setAnalyticsCollectionEnabled(true)` after consent.
- **Consent Mode v2**: `setConsent` with `analytics_storage`, `ad_storage`, `ad_user_data`,
  `ad_personalization`. Google requires it to keep ads measurement and personalization for EEA
  users. Revoking clears user properties.
- **iOS**: tracking across other companies' apps needs App Tracking Transparency; without
  permission the advertising ID is zeros. React Native Firebase does not link `AdSupport` by
  default: keep it that way unless ads need it. Analytics inside your own apps works without ATT.
- **ATT prompt, if needed**: a screen explaining the benefit first, then the system prompt, never
  on first launch. Opt-in rate and ID collection rate are different numbers.
- **Declarations** (stage 14): Play Data Safety: App interactions (App activity), Crash logs and
  Diagnostics (App info and performance), Device or other IDs; purpose Analytics. Apple: App
  Privacy plus each SDK's privacy manifest. A processor acting only for you is not "sharing";
  an SDK that reuses data for third-party ads is.

## Checking events before release

- **DebugView**: Android `adb shell setprop debug.firebase.analytics.app <package>`; iOS launch
  argument `-FIRDebugEnabled`. Without debug mode, events arrive in batches of about an hour.
- Each batch: run the journeys it touched and confirm each planned event appears once, with
  the right parameters, and no event outside the plan.
- Debug traffic reaches the BigQuery export by default: filter it out.
- The `explorer-tester` and the E2E specs never run against the production project.

## Stability: crashes and vitals

| Source | What it shows | Note |
| --- | --- | --- |
| Crashlytics (free) | Native crashes, JS errors, ANRs, non-fatals, breadcrumbs, alerts | Account ID only; custom keys: version, OTA update ID, screen |
| Sentry (free developer tier) | JS errors with source maps, native crashes, tracing, mobile session replay | When readable JS stacks across OTA updates or performance traces matter; upload source maps on every build **and** every EAS Update |
| Android vitals (Play Console) | User-perceived crash rate and ANR rate, 28-day window | Over **1.09% crashes** or **0.47% ANRs** overall (or 8% on a single device model), Play can lower visibility and show a warning on the listing. Rates are per daily user, so they differ from Crashlytics |
| Pre-launch report (Play) | Crashes, accessibility and performance on real devices | Free, runs on each upload: read it before the closed test |
| Xcode Organizer / App Store Connect | iOS crashes, hangs, launch time | Only from users who share diagnostics |

Staged rollout (stage 14) moves to the next step only when crash-free users and vitals are not
worse than the previous version.

## Product analytics: Firebase first, another tool when it hurts

Google Analytics for Firebase is free, needs a dev build (not Expo Go), and connects to
Remote Config, A/B Testing, audiences for messaging and the raw-event BigQuery export. Start there.

Add a product analytics tool when GA4 funnels and retention reports stop answering questions,
or you need session replay. Free tiers checked in November and December 2026:

| Tool | Free tier | Expo | Pick it when |
| --- | --- | --- | --- |
| PostHog | 1M events/month, replays, flags and surveys; also self-hosted | `posthog-react-native` with Expo packages only; replay needs an extra plugin | You want funnels, replay, flags and SQL in one place, with a hard spending limit |
| Amplitude | 2M events/month, 10K replays | SDK for React Native | Product teams already used to it; strong cohorts |
| Mixpanel | 1M events/month, 10K replays, funnels and retention | SDK for React Native | Simple funnel and retention reports, quick to learn |
| Aptabase, TelemetryDeck | Small free tiers, privacy first | SDKs for React Native | You want counts without personal data and almost no consent work |

Fan out from the same `track()`; do not instrument screens twice.

### A clean PostHog setup

- **Load the SDK only when a key exists**: require it lazily inside the analytics port on the first
  event. Dev and test builds have no key, so they send nothing and do not even load the library.
- **One project per environment** (dev and prod), each with its own key; the build environment
  decides which key goes in.
- **Region chosen once** (US or EU) at project creation; it cannot move later. Pick it by where your
  users are and what your privacy policy says.
- **Billing limit at the free tier** (US$0 cap per product) until you decide to pay: an event storm
  then stops recording instead of charging.
- **Test traffic out**: identify test, E2E and store review accounts by their e-mail domain or a
  `is_test` person property and exclude them with an internal and test users filter. Never call
  `identify` with an e-mail; use the account id.
- **Same event names as the plan** (`templates/event-plan.md`); screen views come from the router,
  not by hand.
- **Opt-out is a decision, not a default**: if you keep analytics on for everyone, collect only usage
  events (no content, no personal data), state it in the privacy policy with its legal basis, and
  offer a contact to object; if your audience or region requires consent, ask before the first
  event. Record the choice as a D##.
- **MCP**: PostHog has an MCP server; with a personal key (read scopes) the agent can answer "where
  do people drop?" without you opening the dashboard.

## Experiments

- **In the app**: Firebase A/B Testing on Remote Config parameters (paywall copy, onboarding
  length, trial length), with retention or a planned event as the goal metric. For price and trial
  tests, judge by cohort revenue from the subscription service or your server, net of refunds:
  analytics revenue counts devices and misses renewals with the app closed.
- Before testing, compute the minimum detectable effect with your real traffic (95% confidence, 80%
  power, 2 to 4 weeks). If it is above 10 to 15%, test bigger changes, test higher in the funnel
  (ads, store experiments) or do research instead.
- Every test has guardrails: refunds, first renewal, cancellations in the first hours.
- **On the listing**: Product Page Optimization and store listing experiments
  (`recipe/15-after-launch.md`).
- One hypothesis, a control, a decision written before starting, and enough users: with little
  traffic the result is noise. A losing variant is also a result: record it as a D##.

## Acquisition and attribution

**Free, at launch:**
- Store consoles split installs by source (search, browse, referral, campaign).
- **Google Play**: add `utm_source`, `utm_medium`, `utm_campaign` to the `referrer` of the Play
  link. Firebase Analytics reads the Play install referrer for the first open.
- **App Store**: campaign links with a provider token (`pt`) and campaign token (`ct`), created in
  App Store Connect; results in App Analytics.
- One link per channel (site, social bio, newsletter, QR code on a flyer).
- An optional "How did you hear about us?" in onboarding, saved as a user property: cheap
  attribution for word of mouth, creators and search. Reliable with one or two paid networks,
  misleading when spend is spread across many.
- Before paying for ads, check the listing's conversion against the category benchmark both
  consoles show; below the median, fix the listing first.

**Only with paid traffic on more than one network:**
- A mobile measurement partner (AppsFlyer, Adjust, Branch) deduplicates installs between networks.
  Attribution shows who was on the path, not what caused the install: before scaling a channel,
  run a holdout (pause it in one region and compare).
- iOS ad networks report through SKAdNetwork / AdAttributionKit: delayed, aggregated postbacks
  (three windows: days 0 to 2, 3 to 7, 8 to 35; fine conversion value only in the first).
  Map the few values to the events that predict revenue (activation, trial start).
- Fraud signals: install seconds after the click, or a day later in bulk; good-looking conversion
  with zero retention. Validate purchases on the server (stage 13).
- Optimize spend by cohort revenue and retention, not by cost per install.

## Deep links

- Firebase Dynamic Links is shut down: use **Android App Links** (`assetlinks.json`) and **iOS
  Universal Links** (`apple-app-site-association`) on the app's domain; Expo Router maps the path
  to the screen.
- Every link that opens the app carries its campaign parameters through to `track()`.
- Deferred deep link (opening the right screen after installing) needs a provider, or on Android
  the install referrer. Only build it when invites or campaigns depend on it.

## Uninstalls and re-engagement

- Play Console shows uninstalls by day; on Android, Firebase logs `app_remove`. Read them by
  cohort and source: a source with many uninstalls is a bad source, even with cheap installs.
- Push: segmented by event ("started but never finished J02"), few and useful. Generic
  blasts bring uninstalls and lost notification permission.
- People who uninstalled can get a custom store listing on Play (`recipe/15-after-launch.md`).

## Launch vs paid traffic

| At launch | When paid traffic starts |
| --- | --- |
| Event plan, typed `track()`, consent, DebugView pass | Attribution provider with deduplication |
| Crashlytics, vitals and pre-launch report reviewed | SKAdNetwork / AdAttributionKit value map |
| Retention D1/D7/D30 by cohort; activation rate | ATT pre-prompt and opt-in test (if ads need it) |
| Campaign links per channel; App Links and Universal Links | Holdout test before scaling; fraud checks |
| Data Safety and App Privacy matching the SDKs | LTV by cohort guiding spend |
