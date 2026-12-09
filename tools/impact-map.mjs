#!/usr/bin/env node
// Says which E2E flows a change needs and which help videos to review, from an impact map.
//
//   node tools/impact-map.mjs --map <map.json> [ref]   changes since <ref> (default: newest tag matching
//                                                      the map's "baseTag", e.g. android-build-*),
//                                                      committed or not
//   node tools/impact-map.mjs --map <map.json> --check validates the map: flows and videos exist,
//                                                      every flow has an area, every screen has an area,
//                                                      every path matches a file
//
// Map format: templates/impact-map.json. Rules and when to use it: recipe/e2e-at-scale.md.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const args = process.argv.slice(2);
const mapArg = args[args.indexOf('--map') + 1];
if (!args.includes('--map') || !mapArg) {
  console.error('usage: impact-map.mjs --map <map.json> [ref] | --check');
  process.exit(2);
}
const root = execFileSync('git', ['rev-parse', '--show-toplevel'], { encoding: 'utf8' }).trim();
const git = (...a) => execFileSync('git', a, { cwd: root, encoding: 'utf8' }).trim();
const map = JSON.parse(fs.readFileSync(path.resolve(mapArg), 'utf8'));
const flowsDir = path.join(root, map.flowsDir);

// Simple glob: ** crosses folders, * stays inside one folder.
function glob(g) {
  const re = g
    .replace(/[.+^${}()|[\]\\]/g, '\\$&')
    .replace(/\*\*\/?/g, '\u0000')
    .replace(/\*/g, '[^/]*')
    .replace(/\u0000/g, '.*');
  return new RegExp(`^${re}$`);
}
const any = (list) => list.map(glob);
const areas = Object.entries(map.areas).map(([name, a]) => ({ name, ...a, re: any(a.files) }));
const core = any(map.core ?? []);
const noE2E = any(map.noE2E ?? []);
const screens = any(map.screens ?? []);
const web = any(map.webOnly ?? []);
const hits = (res, f) => res.some((re) => re.test(f));

if (args.includes('--check')) {
  const errors = [];
  const flows = fs.readdirSync(flowsDir).filter((f) => new RegExp(map.flowPattern ?? '\\.ya?ml$').test(f));
  const videos = map.helpDir ? new Set(fs.readdirSync(path.join(root, map.helpDir)).map((f) => f.replace(/\.json$/, ''))) : null;
  const tracked = git('ls-files').split('\n');
  const cited = new Set(map.smoke ?? []);
  for (const a of areas) {
    for (const f of a.flows) { cited.add(f); if (!flows.includes(f)) errors.push(`${a.name}: flow ${f} does not exist`); }
    if (videos) for (const v of a.help ?? []) if (!videos.has(v)) errors.push(`${a.name}: help video ${v} does not exist`);
    a.files.forEach((g, i) => { if (!tracked.some((f) => a.re[i].test(f))) errors.push(`${a.name}: ${g} matches no file`); });
  }
  (map.smoke ?? []).forEach((f) => { if (!flows.includes(f)) errors.push(`smoke: flow ${f} does not exist`); });
  flows.filter((f) => !cited.has(f)).forEach((f) => errors.push(`flow ${f} is in no area`));
  tracked
    // Layout and special route files (_layout, +not-found) are not screens.
    .filter((f) => hits(screens, f) && !/^[_+]/.test(path.basename(f)) && !areas.some((a) => hits(a.re, f)) && !hits(core, f))
    .forEach((f) => errors.push(`screen with no area: ${f}`));
  if (errors.length) { console.log(errors.join('\n')); process.exit(1); }
  console.log(`map ok: ${areas.length} areas, ${cited.size} flows`);
  process.exit(0);
}

const base = args.find((a, i) => !a.startsWith('--') && args[i - 1] !== '--map')
  ?? git('tag', '-l', map.baseTag ?? '*', '--sort=-version:refname').split('\n')[0];
if (!base) { console.log('No base: pass a ref (e.g. origin/main) or set "baseTag" in the map.'); process.exit(1); }

const changed = new Map();
for (const l of git('diff', '--numstat', base, '--').split('\n').filter(Boolean)) {
  const [a, r, f] = l.split('\t');
  changed.set(f, (Number(a) || 0) + (Number(r) || 0));
}
for (const f of git('ls-files', '--others', '--exclude-standard').split('\n').filter(Boolean)) {
  if (!changed.has(f)) changed.set(f, fs.readFileSync(path.join(root, f), 'utf8').split('\n').length);
}

const ignore = /(^docs\/|\.test\.[jt]sx?$|__tests__|\.md$)/;
const touched = new Map();
const direct = new Set();
const coreHits = [];
const webHits = [];
const unmapped = [];
let lines = 0;
for (const [f, n] of changed) {
  if (f.startsWith(`${map.flowsDir}/`)) {
    // A flow or its seed changed: run that flow.
    const m = path.basename(f).match(map.flowIdPattern ? new RegExp(map.flowIdPattern) : /^(?:seed-)?([a-z]+\d+[a-z]?)/);
    if (m) fs.readdirSync(flowsDir).filter((x) => x.startsWith(m[1]) && /\.ya?ml$/.test(x)).forEach((x) => direct.add(x));
    continue;
  }
  if (ignore.test(f) || hits(noE2E, f)) continue;
  lines += n;
  if (hits(core, f)) coreHits.push(f);
  const found = areas.filter((a) => hits(a.re, f));
  for (const a of found) {
    const t = touched.get(a.name) ?? { area: a, files: [], ui: false };
    t.files.push(f);
    t.ui ||= hits(screens, f) || /\.(tsx|jsx|vue|svelte|dart|swift|kt)$/.test(f);
    touched.set(a.name, t);
  }
  if (found.length || hits(core, f)) continue;
  if (hits(web, f)) webHits.push(f);
  else if ((map.appRoots ?? []).some((r) => f.startsWith(r))) unmapped.push(f);
}

const broad = coreHits.length > 0 || touched.size >= (map.broadAreas ?? 3) || lines > (map.broadLines ?? 400);
const minimum = new Set([...direct, ...[...touched.values()].map((t) => t.area.flows[0]), ...(coreHits.length ? (map.smoke ?? []).slice(0, 3) : [])]);
const full = new Set([...direct, ...[...touched.values()].flatMap((t) => t.area.flows), ...(broad ? map.smoke ?? [] : [])]);
const videos = [...new Set([...touched.values()].filter((t) => t.ui).flatMap((t) => t.area.help ?? []))];

console.log(`Base: ${base} · ${lines} changed lines that matter`);
for (const t of touched.values()) console.log(`• ${t.area.name}: ${t.files.length} file(s)${t.ui ? ', with UI' : ''}`);
if (coreHits.length) console.log(`• core (affects the whole app): ${coreHits.slice(0, 5).join(', ')}${coreHits.length > 5 ? '…' : ''}`);
if (unmapped.length) console.log(`• not in the map (add to it): ${unmapped.join(', ')}`);
if (webHits.length) console.log(`• web only: run the web E2E suite, not the native flows`);
if (!full.size) {
  console.log('No app screen or rule changed: no native E2E needed.');
  process.exit(0);
}
console.log(`\nSize: ${broad ? 'BROAD (core, several areas or many lines): area flows + smoke set' : 'TARGETED: only the flows of the areas touched'}`);
console.log(`Minimum (urgent fix, one per area): ${[...minimum].join(' ')}`);
console.log(`Full (${full.size}): ${[...full].join(' ')}`);
if (map.runCommand) {
  const list = [...full];
  console.log(`\nRun (batches of ${map.batch ?? 3}):`);
  for (let i = 0; i < list.length; i += map.batch ?? 3) console.log(`  ${map.runCommand.replace('{flows}', list.slice(i, i + (map.batch ?? 3)).join(' '))}`);
}
if (videos.length) console.log(`\nHelp videos to review (the screen changed; redo if the steps changed): ${videos.join(', ')}`);
