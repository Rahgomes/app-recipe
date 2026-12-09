// Checks whether a newly added package can ship over the air (no native code reaches the phone).
// Used by ota-or-build.sh when JS_ONLY_PKG is set; can also run alone:
//
//   node tools/js-only-check.mjs <package> <app dir> <app package.json at the last build>
//
// Exits 1 when the package, or a package it loads, has native code, or when it loads a module that
// is not in the installed binary outside a try block (a lazy optional require is fine).
// It follows only what the app loads: from the package entry ("react-native" field, then "main"),
// through relative requires, so build tooling inside the package does not cause false alarms.
import fs from 'node:fs';
import path from 'node:path';
import { builtinModules } from 'node:module';

const [pkg, appDir, basePkgJson] = process.argv.slice(2);
if (!pkg || !appDir || !basePkgJson) {
  console.error('usage: js-only-check.mjs <package> <app dir> <package.json at the last build>');
  process.exit(2);
}
const base = JSON.parse(fs.readFileSync(basePkgJson, 'utf8'));
const inBinary = new Set(Object.keys({ ...base.dependencies, ...base.devDependencies }));
// Always in a React Native / Expo binary.
for (const name of ['react', 'react-native', 'react/jsx-runtime', '@babel/runtime', 'expo']) inBinary.add(name);
const errors = [];
const seen = new Set();

const root = (m) => (m.startsWith('@') ? m.split('/').slice(0, 2).join('/') : m.split('/')[0]);

function locate(name, from) {
  for (let dir = from; ; dir = path.dirname(dir)) {
    const candidate = path.join(dir, 'node_modules', name);
    if (fs.existsSync(path.join(candidate, 'package.json'))) return candidate;
    if (dir === path.dirname(dir)) return null;
  }
}

function nativeMarker(dir) {
  for (const n of ['android', 'ios', 'expo-module.config.json', 'react-native.config.js']) {
    if (fs.existsSync(path.join(dir, n))) return n;
  }
  return fs.readdirSync(dir).find((f) => f.endsWith('.podspec')) ?? null;
}

function resolveFile(p) {
  for (const c of [p, `${p}.js`, `${p}.cjs`, path.join(p, 'index.js')]) {
    if (fs.existsSync(c) && fs.statSync(c).isFile()) return c;
  }
  return null;
}

function loadedFiles(dir, meta) {
  const rn = typeof meta['react-native'] === 'string' ? meta['react-native'] : null;
  const queue = [resolveFile(path.join(dir, rn ?? meta.main ?? 'index.js'))].filter(Boolean);
  const done = new Set();
  while (queue.length) {
    const file = queue.pop();
    if (done.has(file)) continue;
    done.add(file);
    const text = fs.readFileSync(file, 'utf8');
    for (const m of text.matchAll(/require\(\s*["'](\.{1,2}\/[^"']*)["']\s*\)/g)) {
      const target = resolveFile(path.resolve(path.dirname(file), m[1]));
      if (target) queue.push(target);
    }
  }
  return [...done];
}

function insideTry(text, index) {
  const before = text.slice(Math.max(0, index - 400), index);
  const at = Math.max(before.lastIndexOf('try{'), before.lastIndexOf('try {'));
  return at >= 0 && !before.slice(at).includes('catch');
}

function check(name, from) {
  if (seen.has(name)) return;
  seen.add(name);
  const dir = locate(name, from);
  if (!dir) return errors.push(`${name}: not installed`);
  const marker = nativeMarker(dir);
  if (marker) return errors.push(`${name}: has native code (${marker})`);
  const meta = JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8'));
  const ownDeps = new Set(Object.keys(meta.dependencies ?? {}));
  for (const file of loadedFiles(dir, meta)) {
    const text = fs.readFileSync(file, 'utf8');
    for (const m of text.matchAll(/require\(\s*["']([^"'./][^"']*)["']\s*\)/g)) {
      const r = root(m[1]);
      const where = `${name}/${path.relative(dir, file)}`;
      if (builtinModules.includes(r) || r.startsWith('node:')) {
        if (!insideTry(text, m.index)) errors.push(`${where}: Node module "${r}" outside try`);
        continue;
      }
      if (inBinary.has(r) || inBinary.has(m[1])) continue;
      if (ownDeps.has(r)) { check(r, dir); continue; }
      if (!insideTry(text, m.index)) errors.push(`${where}: loads "${m[1]}" outside try and it is not in the binary`);
    }
  }
}

check(pkg, path.resolve(appDir));
if (errors.length) {
  console.log([...new Set(errors)].slice(0, 15).join('\n'));
  process.exit(1);
}
console.log(`ok: ${[...seen].join(', ')} have no native code; modules outside the binary only inside try`);
