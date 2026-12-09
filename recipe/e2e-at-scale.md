# E2E at scale: Maestro and Playwright for the whole app

**Goal:** every journey of the app (and of its web pages) has an E2E flow, they run on a budget,
and a red run says something about the app, not about the emulator.
**Gate:** the regression runs green in batches before every build, and the nightly smoke set is
green on the main branch.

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

**Nightly: a smoke set, not the regression.** Eight or so critical journeys (login, the main
action, payment, the public page, a purchase screen, admin) run at night on the main branch, only
if main changed. The full regression runs in batches before each build. A nightly that runs all
flows at once overruns its timeout and fails for reasons that are not bugs.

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

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 8 | CI job with the flows input, APK cache and artifacts |
| 9 | Base seed and test accounts with the first two journeys |
| 10 | One flow per journey the batch touched; coverage table updated |
| 14 | Full regression in batches before the build that goes to review |
| 15 | Nightly smoke on main; flakes logged with their fix |
