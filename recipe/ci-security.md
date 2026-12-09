# CI security: secrets, dependencies and the checks that cry wolf

**Goal:** the security jobs in CI stay meaningful: a red job means something to fix, every
exception has a reason and an expiry date, and nobody learns to ignore them.
**Gate:** secret scan and dependency scan green on the branch that goes to the store, with every
exception written in the repo.

Stage 8 turns the scanners on. This chapter is about living with them. Checked in December 2026.

## 1. Secret scanning (gitleaks)

- Run it in pre-commit (staged files) and in CI (the whole history). They see different things: a
  clean pre-commit does not mean a clean history.
- **Real finding**: revoke and reissue the secret first, then clean the history if needed. Removing
  the commit does not un-leak a key that was pushed.
- **False positive**: test UUIDs, idempotency keys in tests, a demo token in a public example,
  storage key names that look like keys. Add the finding's fingerprint to `.gitleaksignore` with a
  comment saying what it is and who checked it. Never relax a rule globally.
- **Public by design** (a web Firebase config, a publishable payments key, an analytics project key):
  allowlist the exact path in `.gitleaks.toml` with the reason. These still need protection: rules,
  App Check, API key restrictions.
- Changes to the scanner's exceptions are reviewed by the owner like any security decision.

## 2. Dependency scanning (osv-scanner, Dependabot)

New advisories appear every week on packages you did not touch, so a green branch turns red on its
own. Triage each one:

| Question | If yes |
| --- | --- |
| Is the package in what ships (app bundle, function runtime, site bundle)? | Fix now |
| Is there a fix in the same major version? | Add an override (`pnpm.overrides`, `resolutions`) to the fixed patch and run the full suite |
| Only a new major fixes it, and it is tooling (CLI, bundler, test runner, emulator)? | Ignore with reason and an expiry date, and re-check on the date |
| Does the vulnerable code path need input you do not give it (a server feature used as a client, a parser fed only your own files)? | Say so in the reason; still set an expiry |

```toml
# osv-scanner.toml
[[IgnoredVulns]]
id = "GHSA-xxxx-xxxx-xxxx"
ignoreUntil = 2027-03-01
reason = "tar 7 via the Firebase CLI: only extracts packages from the registry on dev and CI machines; fix only in 8.x, not yet accepted by the CLI"
```

- To see where a package comes from: `pnpm why -r <pkg>`. To see whether it ships:
  `pnpm why --prod` per app.
- **Changing the lockfile is a native change** for an Expo app (`recipe/12-build-or-ota.md`):
  dependency fixes ride with the next planned build, not as an OTA update.
- Dependabot alerts read the default branch: if the store branch is not the default, its alerts are
  stale until the merge.

## 3. Checks that are noisy by nature

- **Lighthouse on shared CI runners** varies a lot between runs (the same page scored 0.57 and 0.86
  on consecutive runs). Keep accessibility, SEO and best practices as errors; make performance and
  LCP warnings in CI; measure performance for real with PageSpeed Insights on the deployed site, and
  record the numbers in the journal.
- **Native E2E** has its own flakiness: see `recipe/e2e-at-scale.md`.
- A job that is red "as usual" teaches everyone to ignore red. Either fix it, demote it to a warning
  with a reason, or delete it.

## 4. What else to scan

| Check | Tool | When |
| --- | --- | --- |
| Secrets | gitleaks | Pre-commit and CI |
| Dependencies | osv-scanner, Dependabot | CI and weekly |
| Rules | Rules unit tests on the emulator | Every change to rules |
| Unused code and deps | knip | CI; fewer packages, fewer advisories |
| Store data forms vs SDKs | `store-reviewer` subagent | Before each submission |
| Site headers and TLS | Security headers check, SSL Labs | After each site deploy |

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 8 | gitleaks in pre-commit and CI; osv in CI; exception files created empty with a header |
| 12 | Dependency fixes grouped with the next build |
| 14 | Both scans green on the commit that goes to review |
| 15 | Expired ignores re-checked; Lighthouse warnings compared with PageSpeed |
