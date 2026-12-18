#!/usr/bin/env bash
# Engine self-test (used by .github/workflows/explorer-check.yml, also runs on your machine):
# explores an app a few steps as a persona, writes the path as a Maestro flow and replays it.
#   selftest.sh android|ios <app id> <output>
set -euo pipefail
platform="$1" app="$2" out="$(mkdir -p "$3" && cd "$3" && pwd)"
DIR="$(cd "$(dirname "$0")" && pwd)"
export EXPLORER_STATE_ADB="$out/.state" EXPLORER_STATE_SIM="$out/.state" SETTLE=2
if [[ "$platform" == android ]]; then E="$DIR/device.sh"
else E="$DIR/simulator.sh"; "$E" boot --persona low-vision; axe doctor --udid "$(cat "$out/.state/udid")" || true; fi

pick() {  # a named, non-field element in the middle of the screen, shown only once
  python3 -I - "$out/.state/elements.json" <<'PY'
import collections, json, sys
els = json.load(open(sys.argv[1]))
count = collections.Counter(e["name"] for e in els)
top = max((e["y2"] for e in els), default=1)
mid = lambda e: (e["y1"] + e["y2"]) / 2
ok = [e for e in els if e["name"] and count[e["name"]] == 1 and not e["field"] and e.get("control", True) and top * 0.2 < mid(e) < top * 0.9]
if not ok:
    sys.exit("no element to tap")
e = ok[0]
print((e["x1"] + e["x2"]) // 2, (e["y1"] + e["y2"]) // 2, e["name"])
PY
}

"$E" setup "$app" --persona low-vision
"$E" out "$out/low-vision"
"$E" relaunch
"$E" shot
picked="$(pick)" || { echo "FAIL: no element to tap"; exit 1; }
read -r x y name <<<"$picked"
echo "tapping \"$name\" at $x,$y"
"$E" tap "$x" "$y"
"$E" shot
"$E" back
"$E" shot
"$E" errors || true
"$E" flow
cat "$out/low-vision/flow.yaml"
grep -q "tapOn: \"" "$out/low-vision/flow.yaml" || { echo "FAIL: the tap was not kept by name"; exit 1; }
maestro test "$out/low-vision/flow.yaml" --format junit --output "$out/low-vision/replay.xml"

# A second persona only has to start and show the screen (language, theme, text size)
"$E" setup "$app" --persona right-to-left
"$E" out "$out/right-to-left"
"$E" relaunch
"$E" shot
"$E" restore
echo "selftest ok: $platform"
