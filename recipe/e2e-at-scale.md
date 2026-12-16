# E2E at scale: Maestro and Playwright for the whole app

**Goal:** every journey of the app (and of its web pages) has an E2E flow, they run on a budget,
and a red run says something about the app, not about the emulator.
**Gate:** the regression runs green in batches before every build, and the flows the impact map
asks for are green before each over-the-air update.

Stage 10 covers the layers. This chapter is about the day you have 50 flows instead of 5: data,
accounts, batching, flakiness and cost. Checked in December 2026.

## 1. Data: seed per flow, never shared

- **One base seed** creates the accounts and the data every flow can rely on (a business, a few
  clients, services). It runs against the Firebase emulator (or your test backend) before each batch.
- **One extra seed per flow** for what only that flow uses (`seed-r12-client-package.mjs` next to
  `r12-client-package.yaml`). The runner loads every `seed-<flow>*` file it finds, so adding a flow
  never edits the base seed.
- **Dates relative to today**, created by the seed ("in 9 days at 10:00"), never fixed dates that
  expire. Flows that depend on the time of day (opening hours, "today") say so in a comment and
  carry a guard.
- **Flows do not depend on each other's leftovers.** A flow that changes shared state (the weekly
  schedule) reverts it at the end, or uses its own account.
- **Realistic names**, because these runs also record the help videos (`recipe/help-center.md`).

## 2. Accounts per plan

Create one test account per plan and role (`free@e2e`, `paid@e2e`, `pro@e2e`, `admin@e2e`, plus
special states such as "trial ending" or "ads on"). A flow logs in with one account; a flow that
needs two accounts is split in two flows. Test accounts live in an e-mail domain you own, so
analytics and billing can exclude them by domain.

## 3. Running: batches, profiles and inputs

| Practice | Why |
| --- | --- |
| A `workflow_dispatch` input with the list of flows (`flows: "r02.yaml r34.yaml"`) | Run what the batch touched, not everything |
| About 3 flows per CI job | Long runs on a shared emulator end in `DeviceServerDied` and cascade failures |
| Two device profiles: a light default and a phone-sized one for videos | The default is faster; the video profile matches real phones and the help center |
| Cache the built APK by a fingerprint of native inputs | Most runs skip the 20 minute native build |
| Start the backend emulator after the app build | Small runners run out of memory doing both |
| Upload screenshots, video, the command log and logcat as artifacts | A red run must be diagnosable without rerunning |
| Retry a failed flow once, in the same job | Separates a flake from a bug; a flow that needs the retry twice in a week gets fixed |

**On demand, not by the clock.** When the main branch changes rarely (a planned release, an
occasional over-the-air fix), a nightly run repeats what already passed before the release and
burns CI minutes. Run what the change touches, chosen by the impact map (section 7), and the full
regression in batches only before a store build. If you do keep a nightly, make it a smoke set of
about eight critical journeys that runs only when main changed: all flows at once overrun the
timeout and fail for reasons that are not bugs.

## 4. Flakiness: causes we hit and the fix

| Symptom | Cause | Fix |
| --- | --- | --- |
| Tap does nothing on a small screen | Target below the fold or under a sticky footer | `scrollUntilVisible` with `centerElement: true` before the tap |
| `hideKeyboard` closes a sheet or leaves the screen | On Android it sends "back" when the keyboard is already closed | Only hide the keyboard right after typing; never as a habit |
| Element "not found" though it is on screen | A modal tip covers it; the accessibility tree hides what is behind | Dismiss tips (`Got it`) in a repeat loop before asserting |
| First tap after a toast is ignored | The toast or an animation still holds the touch | `waitForAnimationToEnd`, then tap with `retryTapIfNoChange`, or tap again when the next screen did not appear |
| Same text in two places on the web (list and side menu) | Playwright strict mode | Scope to a region or use `.first()` with a comment saying why |
| Web test times out at the end | axe on a heavy page (video, long lists) | Raise that test's timeout; do not raise the global one |
| Console error in a web test | The static test server has no backend route | Mock the route in the test (`page.route`), and keep one real-backend smoke elsewhere |
| Everything fails after one flow | Emulator crashed | Smaller batches; restart the emulator between batches |
| A flow passes alone and fails in the batch | It depends on data another flow changed | Its own seed and its own account |

Write down every new flake with its fix (in the flow, as a dated comment, and in the journal).
After two retries on the same symptom, stop retrying and change the flow.

## 5. Coverage you can show

Keep a coverage table: journey, flow file, account, what it asserts, help video yes or no, and the
conscious exceptions (what cannot run in an emulator, such as a real store purchase, and what
covers it instead: a unit test, a production test track). "100% of the app" means every row is a
flow or a named exception.

## 6. Cost

- Native E2E is the most expensive thing in CI (25 to 50 minutes per job on a hosted runner, more
  with a cold native build). Set a monthly budget alert and look at minutes per week.
- Batches run in sequence, not all in parallel, when the budget is tight.
- Web E2E (Playwright) is cheap: run it on every push of the site.
- Device clouds (Firebase Test Lab, BrowserStack, AWS Device Farm) make sense for a matrix of real
  devices before a launch, not for daily regression.

| Tool | Good for | Watch out |
| --- | --- | --- |
| Maestro | Readable YAML flows, records video, runs in CI with an emulator | `hideKeyboard` on Android, needs scroll before tapping |
| Detox | Gray-box tests that wait for the JS thread to be idle | More setup, tied to the RN version |
| Appium | Cross-platform, many languages | Slow and verbose for an indie team |
| Playwright | Web pages and the web build of the app, axe, video, clock control | Strict mode, a stopped clock freezes axe |

## 7. Impact map: run only what the change touches

An urgent over-the-air fix cannot wait an hour for the whole suite, and a change to one screen does
not need 50 flows. Keep a map in the repo that links files to flows and help videos, and let a
script read the diff.

| Map entry | Holds |
| --- | --- |
| Area | A name ("booking"), the file globs that make it up (screens, feature folder, domain rules, backend functions), its flows (main flow first) and its help videos |
| Core | Files every screen depends on (root layout, UI kit, data layer, platform wrappers, database rules): touching them pulls the smoke set |
| No E2E | Telemetry, legal text, styles of the website: change them without native flows |
| Web only | Website pages: the web E2E suite covers them, not the native flows |

`tools/impact-map.mjs --map <map.json> [ref]` (template `templates/impact-map.json`) answers:

| Output | Use it for |
| --- | --- |
| **Targeted** or **broad** | Broad when core changed, 3 or more areas, or 400+ lines: area flows + smoke set |
| **Minimum** | One flow per area touched (plus 3 smoke flows when core changed): the urgent fix path, minutes instead of an hour |
| **Full** | Every flow of the areas touched: before a normal release of that area |
| **Run commands** | Ready `workflow_dispatch` calls in batches of 3 |
| **Help videos to review** | Areas whose screens changed: redo the video if the steps changed (`recipe/help-center.md`) |
| **Not in the map** | App files with no area: add them before trusting the answer |

When it is worth it, and when it is not:

- **Worth it** from about 15 flows, or as soon as over-the-air fixes happen with real users.
- **Not worth it** with a handful of flows: just run them all.
- **Skip E2E** when the map says nothing native changed (tests, docs, website only): unit tests and
  the web suite are enough.
- The agent runs the map after every batch and before every over-the-air update, shows the minimum
  and full lists and the videos, and the person decides what to run. The agent never triggers paid
  CI runs on its own.

Keeping it honest: `--check` in pre-commit fails when a flow is in no area, a screen file has no
area, a path matches nothing, or a flow or video in the map does not exist. A new screen therefore
cannot leave the radar of tests and help videos. Wire it into the over-the-air guard too, so every
`--check` of `tools/ota-or-build.sh` also prints the impact.

## 8. Action catalog: no action without a flow

The impact map knows about files. It does not notice a new save button inside a screen that is
already mapped. A small catalog closes that gap: one typed list of everything a person can do.

| Field | Example |
| --- | --- |
| Name | `booking_create`, fixed, never shown to the person |
| Starts at | Screen, sheet or dialog that opens it |
| Completed by | The call that saves it (`POST /bookings`, a callable, a repository method) |
| Who | Visitor, customer, admin |
| Covered by | Flow file, or a named exception (real purchase, real push) |

**The test that keeps it true** (unit level, under a second): it scans the code for every call that
writes and every dialog or sheet with a fixed title, and fails when one is missing from the catalog;
it also fails when the catalog cites something that no longer exists. Scan the folders, never a
hand-written list: a list only confirms what someone remembered.

- Start it when the app has real users or an admin area; with five journeys the coverage table is enough.
- The first run usually finds forgotten dialogs and dead routes. Fix the catalog before writing flows.
- The same names feed the product events (`recipe/analytics.md`, "Flow events"), so "is it tested?"
  and "do people finish it?" are asked about the same thing.

**Reading a red run**: before calling it a bug, open the log and find the cause written there. Server
not up, connection refused and emulator gone are environment: rerun that batch and report it apart.
The same test taking the environment down twice is a bug until proven otherwise.

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 8 | CI job with the flows input, APK cache and artifacts |
| 9 | Base seed and test accounts with the first two journeys |
| 10 | One flow per journey the batch touched, added to an area of the impact map; action catalog and coverage table updated |
| 14 | Full regression in batches before the build that goes to review |
| 12 | Impact map before every over-the-air update: minimum flows for urgent fixes |
| 15 | Flows chosen by the impact map, on demand; flakes logged with their fix |
