# Release day: from the dev branch to production without surprises

**Goal:** everything that was tested in dev (app, site, backend, config) reaches production in one
planned move, in an order where nothing breaks for people still on the old app.
**Gate:** backup done, every step verified before the next, store builds checked for production
keys, and dev and main pointing at the same commit afterwards.

Use this when a long-lived dev branch (a "v2") goes to main, or for any release that touches backend
and app together. Small JS fixes go over the air (`recipe/12-build-or-ota.md`) and do not need it.
Template: `templates/release-checklist.md`. Checked in December 2026.

## 1. Inventory before touching anything

Compare production with the dev branch, area by area, and write the table in the journal:

| Area | How to compare | Typical finding |
| --- | --- | --- |
| Functions | `firebase functions:list --json` in both projects | New functions, a secret the new code needs that prod does not have |
| Rules and indexes | `git diff main..dev -- firestore.rules firestore.indexes.json storage.rules` | New indexes (deploy first, they take minutes to build) |
| Remote Config | Download prod's template, diff with the repo template | New keys; values someone changed by hand in the console |
| Secrets and config | Secret names used in code vs secrets in prod; `.env.<project>` files | A secret missing in prod breaks the deploy |
| Build env vars | `EXPO_PUBLIC_*` used by the app vs the production environment in EAS | Analytics or monitoring keys only in dev |
| Site | Build variables, sitemap, robots, links to stores | Store buttons that would 404 while the app is in closed test |
| Native | Changes since the last store build tag | Almost always: a new build is needed |
| Dependencies | The CI vulnerability scan on the dev branch | New advisories (`recipe/ci-security.md`) |

## 2. Compatibility with the app people already have

The new backend goes live before the new app reaches phones, and some people never update quickly.

- **Rules**: run the old app's rules tests (checkout main in a worktree) against the new rules
  file. All green means the installed app can still read and write.
- **Data**: new fields are optional; never rename or remove a field the old app reads in the same
  release. Remove it a release later.
- **Functions**: callables keep accepting the old payload.
- **Config**: a new Remote Config key has a default in code, so old apps ignore it safely.

## 3. Backup

Export the production database before any deploy (`exportDocuments` to a bucket of the same project,
or the console's import/export page). Record the operation name and the document count in the
journal. No backup, no bulk data changes in the release.

## 4. Merge

- Tag where main is now (`pre-release-<date>`): that is the rollback point for code.
- If main has nothing that dev lacks, fast-forward; otherwise merge with review.
- CI on main must be green before the deploy.

## 5. Deploy order

| # | What | Why in this order |
| --- | --- | --- |
| 1 | Indexes | Queries of the new code fail until indexes finish building |
| 2 | Database and storage rules | Already proven compatible with the old app in section 2 |
| 3 | Remote Config | Adds keys; check that existing values did not change after the deploy |
| 4 | Secrets | A function that declares a secret refuses to deploy without it |
| 5 | Functions | All of them; quota errors (HTTP 429) are retried by the CLI, check the final list against the dev list |
| 6 | Site | Build with production variables; check the output before deploying (below) |
| 7 | Store builds | Only after the backend is live and smoke-tested |

**Check the site build before deploying**: indexable (no `noindex`), the production project id
present, no dev project id, sitemap in `robots.txt`. Search for the dev project id as a config value,
not a bare word: a custom URL scheme like `myapp-dev://` can legitimately appear in the bundle.

## 6. Smoke test production

Right after each layer: every public route returns 200, a 404 page for a missing path, API routes
answer (a 405 on GET for a POST-only route means the function is there), login works, one real
journey on the old installed app still works.

## 7. Store builds

- Build production Android and iOS from the merged commit; the build number increments by itself
  (`autoIncrement` with remote versions).
- **Check the artifact before uploading**: unzip the AAB, open the JS bundle and confirm the
  production keys are there and the dev ones are not (payments key, OAuth client id, project id,
  analytics key).
- Upload by API as a **draft** in the internal and closed tracks (Google Play Developer API);
  iOS goes to TestFlight with `eas submit`. Sending for review stays with the owner.
- Tag the commit with each store build (`android-build-<code>`, `ios-build-<n>`): the OTA guard
  compares against these tags from now on.
- New dev builds from the same commit, so dev and production run the same native code and the
  dev OTA guard is clean too.

## 8. After

- The "update available" notice (Remote Config with the latest store version) changes only after
  the store approves the build.
- Ask search engines to recrawl the site if pages changed a lot.
- Journal: what was deployed, counts (documents backed up, functions deployed), links to builds,
  the rollback tag, and what is left for the owner (sending for review, consoles).

## Rollback

| Layer | How |
| --- | --- |
| App (JS) | `eas update:rollback`, or republish the previous update |
| App (native) | Halt the staged rollout; the previous build is still in the store |
| Functions and site | Redeploy from the rollback tag |
| Rules and indexes | Redeploy from the rollback tag (indexes can stay) |
| Remote Config | Roll back to the previous template version in the console |
| Data | Import the export from section 3 into a new database first, compare, then decide |

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 12 | Build tags and the OTA guard this release resets |
| 14 | The builds this release produces go to the closed test and to review |
| 15 | Every later release that touches backend and app together follows the same order |
