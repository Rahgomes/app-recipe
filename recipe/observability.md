# Observability: traces, errors and the app that does not open

**Goal:** when something is slow or broken for a real person, you find out before they write to
support, and you can see where the time went across app, site and backend.
**Gate:** a test error from each layer (app, site, functions) appears in your tool with the right
environment and release, and one slow request can be followed end to end.

`recipe/analytics.md` covers crashes and vitals from the stores. This chapter adds traces, structured
errors and the case store dashboards miss: the app that closes before it can report anything.
Checked in December 2026.

## 1. What to send, from where

| Layer | Send | Keep it cheap |
| --- | --- | --- |
| App | Errors with release, OTA update id and screen; slow screens; failed requests | Sample traces (10 to 20%), always send errors |
| Site | Page load, route changes, client errors; the public page of a user as `/:page`, never the real slug | Same sampling; strip query strings |
| Functions / API | One span per call with its trigger, duration and result; cold starts | Wrap the handler once, not each function by hand |
| Database | Slow queries, rejected rules (count, not content) | Aggregate; never log documents |

Every event carries `service`, `environment` (`dev`, `prod`), `release` (app version + OTA update id,
or the site build) and an anonymous account id. Without the environment, dev noise hides prod.

## 2. OpenTelemetry first, vendor second

Instrument with OpenTelemetry (OTLP over HTTP) and send to a collector: the code does not change when
the tool behind it changes.

- **App and site**: a small wrapper over `fetch` and navigation that creates spans and posts batches
  to the collector with a public ingestion key. The key only allows writing; rotate it if abused.
- **Functions**: wrap the function factory (`onCall`, `onRequest`, triggers) so every function is
  traced; the wrapper is a no-op when the collector URL is not configured, so local tests and the
  emulator are untouched.
- **Secrets**: the ingestion key for the backend lives in the secret manager; the URL and the
  environment name are plain config per project (`.env.<project>`).
- **Turn it on per environment**: dev first, prod after a week of looking at dev data.

| Tool | Free tier (Dec 2026) | Good for | Watch out |
| --- | --- | --- | --- |
| SigNoz (self-hosted) | Free, your server | Traces, logs and metrics in one place, OTLP native | You run it: disk, backups, upgrades; keep it on a private network |
| Grafana Cloud | Free tier with monthly limits | Dashboards and alerts many teams know | Three products (Tempo, Loki, Mimir) to learn |
| Sentry | Free developer tier | Readable JS stacks with source maps, mobile replay, release health | Upload source maps on every build and every OTA update |
| Honeycomb | Free tier by events | Asking new questions of traces | Less about crash reports |
| Datadog / New Relic | Trials, then paid | Large teams, many services | Cost grows fast with hosts and logs |
| Crashlytics | Free | Native crashes, ANRs, alerts | Not traces; pair it with one of the above |

A common indie setup: Crashlytics for native crashes, Sentry or an OTLP backend for JS errors and
traces, store vitals as the referee.

## 3. The app that closes on open

Crash reporters start after the JS bundle loads. If the bundle crashes at startup (a bad OTA update,
a missing native module, a config error), nothing is reported and the person just sees the app
close.

- **Boot guard**: write a marker before loading the app and clear it when the first screen renders.
  If the marker is still there on the next launch, count a failed boot. After 2 or 3 failed boots
  in a row, open a **safe mode** screen (plain React Native, no data, no network): "Something went
  wrong, try again" plus a button to send a report.
- **A new OTA update resets the count**, so a fix that arrives over the air gets a clean try.
- **Native exit reasons**: Android `ApplicationExitInfo` and iOS MetricKit report why the process
  ended last time; read them on the next launch and send them with the release.
- **Do not count quick reopenings as crashes**: someone opening and closing the app twice in 5
  seconds is not a failed boot. Wait a couple of seconds after the first screen before clearing.
- A small server endpoint receives these reports and alerts you when the same release fails for
  more than one person.

## 4. Alerts that matter

| Alert | Threshold to start with |
| --- | --- |
| New error type in prod | First occurrence, once per release |
| Failed boots for one release | 2 distinct people |
| p95 of a key journey request | Above its budget from the PRD (`recipe/performance.md`) for 15 minutes |
| Function error rate | Above 2% for 10 minutes |
| Store vitals | The Play thresholds in `recipe/analytics.md` |

Alerts go to one channel you read (e-mail, chat, push), with the release in the message. An alert
nobody acts on gets deleted.

## 5. Privacy

- No personal data in spans or logs: ids, not names, phones or e-mails; the public page path as a
  pattern, not the real slug; never request bodies.
- Mention monitoring and the processor in the privacy policy and the store data forms (diagnostics).
- Test and review accounts are tagged so their data can be filtered out.

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 8 | Wrappers in app, site and functions; collector URL per environment; boot guard and safe mode |
| 10 | A test that the wrapper is a no-op without config, and that safe mode opens after the failed boots |
| 14 | Prod turned on before the closed test; data forms updated |
| 15 | Alerts on, read with store vitals during the staged rollout |
