<div align="center">

<img src="docs/images/banner.gif" alt="App recipe: from idea to store in seven phases, tested on React Native, Expo and Firebase, process fits any stack" width="100%">

A skill, a set of subagents and small tools that guide a mobile app from a loose idea to a
published, monetized app on Google Play and the App Store.

[![MIT license](https://img.shields.io/badge/license-MIT-7cf0c4?style=flat-square)](LICENSE)
![16 stages](https://img.shields.io/badge/stages-16-7aa8ff?style=flat-square)
![3 subagents](https://img.shields.io/badge/subagents-3-a993ff?style=flat-square)
![Claude Code and Codex](https://img.shields.io/badge/works%20with-Claude%20Code%20%C2%B7%20Codex%20%C2%B7%20any%20agent-d38bff?style=flat-square)

![The recipe at a glance](docs/images/flow.png)

</div>

## Why this exists

Building an app with AI agents is fast until it isn't: the agent forgets decisions, screens drift
from the code, a secret ends up in the chat, the store rejects the build, nobody knows whether a
change needs a new build or can go over the air. This recipe is the process that survived several
real apps, written down so an agent (or you) can follow it from the first question to the first
download.

- **Gates, not vibes.** Every stage ends with something measured: "CI green on commit x",
  "contrast 7.3:1", "two journeys with green E2E".
- **Small context.** The agent reads only the file for the current stage, never the whole recipe.
- **You stay the owner.** The agent does the technical work; you decide, pay and sign. Secrets never
  pass through the chat.
- **Real traps included.** More than 110 lessons learned, each with its fix (`LESSONS.md`).

## The journey

<p align="center"><img src="docs/images/journey.gif" alt="Animated journey: seven stages light up one at a time, each closing its gate before the next, while the agent context holds only the current stage file" width="100%"></p>

| Phase | Stages | You get | Read |
| --- | --- | --- | --- |
| 💡 **Idea** | 1 | An interview, one question at a time, ending in a superprompt and an app profile | [01](recipe/01-idea-and-superprompt.md) |
| 🗺️ **Product** | 2 to 3 | PRDs, journeys (J##) and screens (S##) with IDs; a technical review that turns conflicts into decisions (D##) | [02](recipe/02-prds-journeys-screens.md) · [03](recipe/03-technical-review.md) |
| 🎨 **Look** | 4 to 6 | Name, brand kit by script, design tokens, every screen as an image before code | [04](recipe/04-name-and-brand.md) · [05](recipe/05-design-system.md) · [06](recipe/06-screens.md) |
| 🧱 **Base** | 7 to 8 | Accounts created by you and configured by the agent through APIs; CI, deny-all rules, a dev build with OTA updates | [07](recipe/07-accounts-and-infra.md) · [08](recipe/08-technical-foundation.md) |
| 🛠️ **Build** | 9 to 10 | A vertical slice first, then batches; unit, component, rules and E2E tests; exploratory testing by personas | [09](recipe/09-building-in-batches.md) · [10](recipe/10-testing-and-quality.md) |
| 🚚 **Ship** | 11 to 13 | Over the air vs native build decided by a script; subscriptions and ads that work in test | [12](recipe/12-build-or-ota.md) · [13](recipe/13-monetization.md) |
| 🏪 **Store** | 14 to 15 | A store listing that gets found and converts, the closed test, review, staged rollout, then measurement and conversion work | [14](recipe/14-stores.md) · [listing](recipe/store-listing.md) · [15](recipe/15-after-launch.md) · [measure](recipe/analytics.md) |

## Any stack, any agent

The recipe was built and tested on React Native + Expo + Firebase, but most of it is process and
store knowledge that does not care how the app is written. Using Flutter, Swift, Kotlin or another
backend? Follow the same stages and swap the technical layer with
[OTHER-STACKS.md](OTHER-STACKS.md).

<p align="center"><img src="docs/images/stacks.gif" alt="Three layers: process and stores stay the same for React Native, Flutter or native; only the technical tools swap" width="100%"></p>

Already have an app? Start at stage 0, an audit that decides whether to harden or rewrite
([00-map](recipe/00-map.md)). The map also shows which stages your app's profile turns on or off.

## Quick start

**With Claude Code** (recommended)

```bash
git clone --depth 1 https://github.com/Rahgomes/app-recipe ~/.claude/skills/app-recipe
# optional subagents: screen checker, store reviewer, explorer tester
mkdir -p ~/.claude/agents && cp ~/.claude/skills/app-recipe/agents/*.md ~/.claude/agents/
```

Then, in any folder, just talk:

> "I have an idea for an app that reminds people to water their plants."
>
> "Here is my superprompt, take it from there."
>
> "Does this change need a new build or can it go over the air?"
>
> "Get the app ready for the Play Store."

**With Codex CLI**: `git clone --depth 1 https://github.com/Rahgomes/app-recipe ~/.codex/skills/app-recipe`.

**With any other agent, or none**: open [recipe/00-map.md](recipe/00-map.md) and follow the stages.
Each one says what to do, what to produce and how to know it is done.

The agent talks to you and writes your app's docs in your language. The recipe itself is in
English only so it can be shared.

## Working modes

| Mode | Who does what | Best for |
| --- | --- | --- |
| Claude only | Claude plans, codes, reviews; images come from any generator you like | Simplest setup |
| Claude + Codex | Claude orchestrates and reviews; Codex implements and generates images, in parallel | Speed with a second pair of eyes |
| Claude + Codex + Antigravity (Gemini) | Gemini checks generated screens against the spec and digests long documents | Apps with many screens |

Details and the briefing format that keeps a delegated agent from crawling your repo:
[WORKING-MODES.md](WORKING-MODES.md).

## Three recipes people ask about most

Speed, money and measurement decide whether an app survives after launch. Each one has its own
chapter, written as a checklist you (or your agent) can apply while coding, with the React Native +
Expo + Firebase way and the equivalent elsewhere. Jump straight to the part you need.

### Fast by default

A slow app loses people, and it is rarely the server's fault: it is a handful of decisions made
early in the code. The chapter sets time budgets per journey, groups the fixes in seven layers,
lists free tools to measure with and gives directives to paste into your agent's brief.

![Fast by default: the same list screen goes from 4.8 s to 1.4 s as seven layers of the checklist light up](docs/images/performance.gif)

| Layer | What it covers |
| --- | --- |
| [1. Perceived speed](recipe/performance.md#1-perceived-speed) | Skeletons, cached data first, optimistic updates, streamed AI answers, debounced search |
| [2. Images and fonts](recipe/performance.md#2-images-fonts-and-static-files) | Resize and compress before upload, device cache, lazy loading, CDN, Brotli, few font weights |
| [3. Lists and rendering](recipe/performance.md#3-lists-and-rendering) | Virtualized lists, a limit on every query, fewer re-renders, animations off the JS thread |
| [4. Startup and bundle](recipe/performance.md#4-startup-and-bundle) | Unused dependencies out, heavy modules on demand, less work before the first frame |
| [5. Network and API](recipe/performance.md#5-network-and-api) | No duplicate calls, parallel requests, timeouts, only the fields you need |
| [6. Server and data](recipe/performance.md#6-server-and-data) | N+1 removed, indexes, queues for slow work, cache, region next to the database |
| [7. Measure in production](recipe/performance.md#7-measure-in-production) | Real users' vitals, traces of slow requests, releases that got slower stop the rollout |

Also in the chapter: [budgets](recipe/performance.md#budgets-decide-them-in-the-prd) ·
[tools](recipe/performance.md#tools-that-help-in-parallel) · [directives for your agent](recipe/performance.md#directives-to-give-your-agent).

### Subscriptions, beyond the paywall

Most revenue is lost after the paywall: failed cards, quiet cancellations, nobody asking why. The
chapter treats every state of a subscriber as a screen and a plan.

![Subscriptions: a subscriber goes from paywall to trial and active, survives a failed payment through the grace period, and stays after a win-back](docs/images/subscriptions.gif)

[Model](recipe/subscriptions.md#1-decide-the-model-in-the-prd-record-it-as-a-d) ·
[Paywall](recipe/subscriptions.md#2-paywall) · [Price](recipe/subscriptions.md#3-price) · [Offers](recipe/subscriptions.md#4-offers-promotions-and-campaigns) ·
[Failed payments](recipe/subscriptions.md#5-involuntary-churn-failed-payments) ·
[Cancellation and win-back](recipe/subscriptions.md#6-voluntary-churn-and-win-back) ·
[Server-side truth](recipe/subscriptions.md#7-server-side-truth-and-security) ·
[Fees by country](recipe/subscriptions.md#8-fees-countries-and-store-programs) ·
[Metrics](recipe/subscriptions.md#9-metrics-for-a-subscription-app)

### Measure what matters

Twelve to twenty planned events, sent through one typed `track()`, answer the only question that
matters early on: where do people give up? Then retention by cohort tells you if the fix worked.

![Measure: events flow through one typed track() into a funnel, the biggest drop is flagged, and retention by cohort improves after the fix](docs/images/measure.gif)

[Event plan](recipe/analytics.md#the-event-plan) · [Definitions](recipe/analytics.md#definitions-to-write-down-per-app-in-the-plan) ·
[Consent](recipe/analytics.md#consent-and-privacy) · [Crashes and vitals](recipe/analytics.md#stability-crashes-and-vitals) ·
[Experiments](recipe/analytics.md#experiments) · [Acquisition](recipe/analytics.md#acquisition-and-attribution) ·
[Deep links](recipe/analytics.md#deep-links)

## Three tools worth a look

### Store screenshots that convert, built from real screens

Real screenshots go in, a connected panorama comes out, cut to the exact sizes of both stores, with
the Play feature graphic, alt texts, a thumbnail preview (how search shows it) and warnings for what
the stores reject. Text is code, so translating or A/B testing a variant is editing a JSON file.

![Store listing: real screens, one JSON file, a connected panorama cut to each store, then checks](docs/images/store.gif)

[recipe/store-listing.md](recipe/store-listing.md) explains what makes people tap install, how
each store ranks apps (ASO) and what gets rejected. Tool:
[tools/store-listing/](tools/store-listing/listing.py), with a ready example.

### An agent that uses your app like a real person

`explorer-tester` drives the web preview (Playwright), an Android device (adb) or an iPhone or iPad
simulator as one of 20 personas: a senior with large fonts, someone in a hurry in dark mode, a user who
loses the network mid-save, a phone in Arabic, someone who types the wrong thing on purpose. No scripts
to write; it reports findings with steps and screenshots, and the path it took becomes a Maestro flow
that keeps the bug fixed.

![Explorer tester: a persona drives the sample app, logs each action and files findings with screenshots](docs/images/explorer.gif)

In our own test against a sample app with six planted bugs, one persona run found five of them plus
two we had not planted. Personas and engines (web, Android, iOS): [tools/explorer/](tools/explorer/personas.md).

### Over the air or a new build, decided by a script

Most changes reach phones in minutes through EAS Update; a native change needs a new build, which
costs build credit, takes 15 to 30 minutes and makes testers reinstall. `tools/ota-or-build.sh`
compares what changed since the last build tag with the list of native paths and tells you which
path to take, then publishes over the air when it is safe.

![The guard: a JS-only commit goes over the air; a commit touching package.json and app.config.ts needs a new build](docs/images/ota.gif)

Rules and the runtime version policy: [recipe/12-build-or-ota.md](recipe/12-build-or-ota.md).
It also checks each store's last build separately, lets a proven pure-JS package (an analytics SDK)
go over the air with [tools/js-only-check.mjs](tools/js-only-check.mjs), and rehearses with `DRY_RUN=1`.

## Shipping with confidence

### Help videos that never go stale

The E2E flow that tests a journey also records it. Cut at each step, narrated, captioned and
published as a help page, with a written step by step that a test keeps in sync with the video.
When the screen changes, the flow changes, and the video is regenerated.

![Help center: an E2E flow records the journey, steps are cut and narrated, captions and thumbnails are generated and a help page is published](docs/images/help-center.gif)

[Pipeline](recipe/help-center.md#2-the-pipeline) · [Tested written steps](recipe/help-center.md#3-the-written-step-by-step-is-tested) ·
[Tools to compare](recipe/help-center.md#5-tools-to-compare) · [E2E at scale](recipe/e2e-at-scale.md) ·
[Impact map: run only what changed](recipe/e2e-at-scale.md#7-impact-map-run-only-what-the-change-touches) ·
[Flaky flows and fixes](recipe/e2e-at-scale.md#4-flakiness-causes-we-hit-and-the-fix)

### Release day, in an order that breaks nothing

A long-lived dev branch goes to production in one planned move: inventory, compatibility with the
app people already have, backup, then indexes, rules, config, secrets, functions and site, smoke
tests, and store builds checked for production keys before they go up as drafts.

![Release day: checks pass, then backend layers deploy in order, smoke tests turn green and store builds go up as drafts](docs/images/release.gif)

[Inventory](recipe/release-day.md#1-inventory-before-touching-anything) ·
[Old app compatibility](recipe/release-day.md#2-compatibility-with-the-app-people-already-have) ·
[Deploy order](recipe/release-day.md#5-deploy-order) · [Rollback](recipe/release-day.md#rollback) ·
[Checklist](templates/release-checklist.md) · [Observability](recipe/observability.md) ·
[CI security](recipe/ci-security.md)

## What is inside

| Path | What it has |
| --- | --- |
| [SKILL.md](SKILL.md) | The orchestrator the agent follows (stages, gates, golden rules) |
| [recipe/](recipe/00-map.md) | The stages, 00 to 15, plus subscriptions (paywall, price, offers, churn), performance (budgets, checklist, tools), store listing, measurement (crashes, analytics, attribution), observability, E2E at scale, help center, CI security, release day, services catalog, libraries and automation by API |
| [templates/](templates/) | Superprompt, interview, app profile, PRD, decisions and backlog, screen spec, event plan, accounts, briefing, journal, release checklist, impact map |
| [agents/](agents/) | Subagents: `screen-checker`, `store-reviewer`, `explorer-tester` |
| [tools/](tools/) | `new-app-docs.sh`, `contrast.py`, `ota-or-build.sh`, `js-only-check.mjs`, `impact-map.mjs`, `check-secrets.sh`, `store-listing/`, `explorer/` |
| [LESSONS.md](LESSONS.md) | More than 110 real traps, by topic, with the fix |
| [OTHER-STACKS.md](OTHER-STACKS.md) | What carries over to Flutter, native or Supabase, and what changes |
| [DESIGN.md](DESIGN.md) | Why the recipe is shaped this way |

## Your conventions, without forking

Create a `LOCAL.md` next to `SKILL.md` with what is yours only: where you keep secrets, your job
queue, your CI, which agents you use. The skill reads it first and it wins over the generic text.
It is ignored by git, so `git pull` keeps you up to date without conflicts.

## Ground rules for secrets

Keys and tokens live in files outside the repository (mode 600) or in the CI and EAS vaults. The
agent uses them by path or variable name and never prints them. Something pasted in a chat by
mistake gets revoked and reissued on the spot. See
[recipe/automation-by-api.md](recipe/automation-by-api.md) for which credential unlocks which
automation. Before sharing a folder, run `tools/check-secrets.sh <folder>`.

## Evolving

The recipe changes as new apps teach new lessons; the commit history is the changelog. Store rules,
prices and library versions are dated where they appear: check the official source on the day you
act. Issues and pull requests with a real trap and its fix are welcome.

## License

[MIT](LICENSE)
