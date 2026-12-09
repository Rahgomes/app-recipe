# Release checklist template

Copy into the journal (or `docs/releases/<date>.md`) for a release that touches backend and app
together. Rules and the why of each step: `recipe/release-day.md`. Tick only what you verified, and
write the measure next to it.

```markdown
# Release <version> · <date>

Dev commit: <sha> · Rollback tag: pre-release-<date> = <sha of main before>

## Before
- [ ] Inventory table filled (functions, rules, indexes, Remote Config, secrets, build vars, site, native, deps)
- [ ] Old app's rules tests green against the new rules: <n>/<n>
- [ ] Full suite green on the dev commit (unit, rules, web E2E, native regression in batches)
- [ ] CI security green (secrets, dependencies) or exceptions written with expiry
- [ ] Production build variables set (analytics, monitoring, store ids, payments key)
- [ ] Missing secrets created in production
- [ ] Backup: operation <name>, <n> documents

## Deploy (stop at the first red)
- [ ] Merge: main = <sha>; CI on main green
- [ ] Indexes
- [ ] Rules (database, storage)
- [ ] Remote Config: <n> keys, existing values unchanged
- [ ] Functions: <n> in prod = <n> in dev, 0 failures in the final list
- [ ] Site build checked (indexable, prod project id, no dev config, sitemap) and deployed
- [ ] Smoke: public routes 200, 404 page, API routes answer, login, one journey on the old app

## Builds
- [ ] Android <version> (<code>): bundle checked for prod keys, draft in internal + closed
- [ ] iOS <version> (<n>): sent to TestFlight
- [ ] Tags: android-build-<code>, ios-build-<n>, dev build tag
- [ ] Dev builds from the same commit
- [ ] OTA guard: "OK over the air, 0 files" on both tracks

## After (owner)
- [ ] Send for review in the consoles
- [ ] "Update available" version raised after approval
- [ ] Search engines asked to recrawl (if the site changed)
```
