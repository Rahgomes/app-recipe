#!/usr/bin/env bash
# Explorer tester iOS engine: iPhone or iPad simulator on a Mac (or a macOS CI runner).
#
#   simulator.sh boot --persona <id>             # starts a simulator of the persona's kind (phone, small-phone, tablet)
#   simulator.sh install <App.app>               # simulator build (.app), not an .ipa
#   simulator.sh setup <bundle-id> --persona <id> # text size, theme, contrast, reduce motion, app language
#   simulator.sh out <output>                    # where to save screenshots and the trace (default ./explorer)
#   simulator.sh open | relaunch                 # opens the app (relaunch = terminate and open)
#   simulator.sh shot                            # screenshot NN.png (in points) + element list
#   simulator.sh elements                        # list: role, name, center x,y, warnings
#   simulator.sh tap X Y | swipe X1 Y1 X2 Y2 | type "..." | key enter|delete
#   simulator.sh scroll down|up | back           # back = swipe from the left edge
#   simulator.sh background                      # home, then back to the app
#   simulator.sh errors                          # crash reports and JS errors since the last request
#   simulator.sh flow                            # turns this run's path into <output>/flow.yaml (Maestro)
#   simulator.sh restore                         # resets text size, theme, contrast and motion
#
# Coordinates are points and match the screenshot. Requires Xcode (xcrun simctl), python3 and AXe
# (brew install cameroncooke/axe/axe). A simulator shares the Mac's network: offline goes to
# web or Android. Personas: personas.json (same file for every engine).
set -euo pipefail
STATE="${EXPLORER_STATE_SIM:-$HOME/.cache/explorer-sim}"
mkdir -p "$STATE"
DIR="$(cd "$(dirname "$0")" && pwd)"
udid() { echo "${UDID:-$(cat "$STATE/udid" 2>/dev/null || echo booted)}"; }
bundle() { cat "$STATE/bundle" 2>/dev/null || { echo "Run 'setup <bundle-id>' first." >&2; exit 1; }; }
output_folder() { local p; p="$(cat "$STATE/pasta" 2>/dev/null || echo ./explorer)"; mkdir -p "$p"; echo "$p"; }
settle() { sleep "${SETTLE:-1.2}"; }
trace() { python3 -I "$DIR/trace.py" log "$STATE" "$(output_folder)" "$@" || true; }
size() { cat "$STATE/size" 2>/dev/null || echo "390 844"; }
need_axe() { command -v axe >/dev/null || { echo "AXe missing: brew install cameroncooke/axe/axe" >&2; exit 1; }; }
ax() {  # AXe input, retried: right after boot the input service can refuse commands for a while
  local i out
  for i in 1 2 3 4 5 6; do
    if out="$(axe "$@" --udid "$(udid)" 2>&1)"; then return 0; fi
    [[ $i -lt 6 ]] && sleep $((i * 3))
  done
  echo "AXe refused after 6 tries: $out" >&2
  axe "$@" --udid "$(udid)" --verbose >&2 2>&1 || true
  return 1
}
persona() {  # persona.py ios <id> → shell variables
  device=phone text=large theme=light locale=en-US contrast=false reduce_motion=false hint=""
  while IFS='=' read -r k v; do
    case "$k" in device) device=$v;; text) text=$v;; theme) theme=$v;; locale) locale=$v;;
      contrast) contrast=$v;; reduce_motion) reduce_motion=$v;; hint) hint=$v;; esac
  done < <(python3 -I "$DIR/persona.py" ios "$1")
}
launch() {
  local loc; loc="$(cat "$STATE/locale" 2>/dev/null || echo en-US)"
  xcrun simctl launch "$(udid)" "$(bundle)" -AppleLanguages "(${loc%%-*})" -AppleLocale "${loc//-/_}" >/dev/null
}
elements() {
  need_axe
  local out w h
  out="$(axe describe-ui --udid "$(udid)" | python3 -I "$DIR/ios_tree.py" "$STATE/elements.json")"
  read -r w h <<<"$(head -1 <<<"$out" | sed 's/width=//; s/height=//')"
  if [[ "${w:-0}" -ge 300 ]]; then echo "$w $h" >"$STATE/size"; fi
  read -r w h <<<"$(size)"
  python3 -I "$DIR/trace.py" screen "$STATE" "$w" "$h" <"$STATE/elements.json" || true
  tail -n +2 <<<"$out"
}

cmd="${1:-}"; shift || true
case "$cmd" in
  boot)
    p="in-a-hurry"; [[ "${1:-}" == "--persona" ]] && p="$2"
    persona "$p"
    u="$(python3 -I - "$device" <<'PY'
import json, subprocess, sys
kind = sys.argv[1]
d = json.loads(subprocess.run(["xcrun", "simctl", "list", "-j", "devices", "available"], capture_output=True, text=True, check=True).stdout)
runtimes = sorted((r for r in d["devices"] if ".SimRuntime.iOS-" in r), key=lambda r: [int(x) for x in r.rsplit("iOS-", 1)[1].split("-")])
def fits(name):
    if kind == "tablet": return name.startswith("iPad")
    if kind == "small-phone": return name.startswith("iPhone SE") or "mini" in name
    return name.startswith("iPhone") and not name.startswith("iPhone SE") and "mini" not in name
for rt in reversed(runtimes):
    found = [x for x in d["devices"][rt] if fits(x["name"])]
    if found:
        best = next((x for x in found if x["state"] == "Booted"), found[-1])
        print(best["udid"], best["name"], sep="\t"); break
PY
)"
    [[ -z "$u" ]] && { echo "No $device simulator installed: add one in Xcode (Window > Devices and Simulators)." >&2; exit 1; }
    id="${u%%$'\t'*}"; name="${u#*$'\t'}"
    xcrun simctl boot "$id" 2>/dev/null || true
    xcrun simctl bootstatus "$id" -b >/dev/null
    # The Simulator window keeps the display drawing; without it AXe refuses input (stale display)
    open -a Simulator --args -CurrentDeviceUDID "$id" 2>/dev/null || true
    sleep 5
    echo "$id" >"$STATE/udid"; echo "Booted: $name ($id) for persona $p" ;;
  install) xcrun simctl install "$(udid)" "$1"; echo "installed: $1" ;;
  setup)
    bid="$1"; shift
    p="in-a-hurry"; [[ "${1:-}" == "--persona" ]] && p="$2"
    persona "$p"
    echo "$bid" >"$STATE/bundle"; echo "$locale" >"$STATE/locale"; echo 0 >"$STATE/n"
    rm -f "$STATE"/trace-n.json "$STATE"/screen.json; touch "$STATE/errors-mark"; date +%s >"$STATE/errors-at"
    u="$(udid)"
    xcrun simctl ui "$u" appearance "$theme"
    xcrun simctl ui "$u" content_size "$text"
    if [[ "$contrast" == true ]]; then xcrun simctl ui "$u" increase_contrast enabled || echo "Warning: this Xcode cannot raise contrast."
    else xcrun simctl ui "$u" increase_contrast disabled 2>/dev/null || true; fi
    xcrun simctl spawn "$u" defaults write com.apple.Accessibility ReduceMotionEnabled -bool "$reduce_motion" || true
    [[ -n "$hint" ]] && echo "Persona $p: $hint."
    echo "Ready: $bid, persona $p (device $device, text $text, theme $theme, contrast $contrast, reduce motion $reduce_motion, language $locale)" ;;
  out) mkdir -p "$1"; echo "$1" >"$STATE/pasta"; echo 0 >"$STATE/n"; rm -f "$STATE"/trace-n.json "$STATE"/screen.json "$1/trace.jsonl"; echo "Screenshots in $1" ;;
  open) launch; settle; trace open; echo ok ;;
  relaunch) xcrun simctl terminate "$(udid)" "$(bundle)" 2>/dev/null || true; sleep 1; launch; sleep 3; trace relaunch; echo ok ;;
  shot)
    n=$(( $(cat "$STATE/n" 2>/dev/null || echo 0) + 1 )); echo "$n" >"$STATE/n"
    file_path="$(output_folder)/$(printf '%02d' "$n").png"
    list="$(elements)"
    xcrun simctl io "$(udid)" screenshot --type=png "$file_path" >/dev/null 2>&1
    read -r w _ <<<"$(size)"
    sips --resampleWidth "$w" "$file_path" >/dev/null 2>&1 || true
    echo "screenshot: $file_path ($(size | tr ' ' x) points; positions on the image = positions to tap)"
    echo "$list"
    if ! xcrun simctl spawn "$(udid)" launchctl list 2>/dev/null | grep -q "$(bundle)"; then
      echo "WARNING: the app is no longer running (crash or closed)."; fi ;;
  elements) elements ;;
  tap) need_axe; trace tap "$1" "$2"; ax tap -x "$1" -y "$2"; settle; echo ok ;;
  swipe) need_axe; trace swipe "$1" "$2" "$3" "$4"
    ax swipe --start-x "$1" --start-y "$2" --end-x "$3" --end-y "$4" --duration 0.4; settle; echo ok ;;
  scroll)
    need_axe; read -r w h <<<"$(size)"; x=$((w / 2)); trace scroll "${1:-down}"
    if [[ "${1:-down}" == "up" ]]; then ax swipe --start-x $x --start-y $((h * 3 / 10)) --end-x $x --end-y $((h * 7 / 10)) --duration 0.4
    else ax swipe --start-x $x --start-y $((h * 7 / 10)) --end-x $x --end-y $((h * 3 / 10)) --duration 0.4; fi
    settle; echo ok ;;
  type)
    # pasted, so accents survive and autocorrect cannot change it
    need_axe; trace type "$1"
    if printf '%s' "$1" | xcrun simctl pbcopy "$(udid)" && ax key-combo --modifiers 227 --key 25; then :
    else ax type "$1"; fi
    settle; echo "typed: check it on the next screenshot" ;;
  key)
    [[ "$1" == back ]] && exec "$0" back
    need_axe; trace key "$1"
    case "$1" in enter) ax key 40;; delete) ax key 42;;
      *) echo "unknown key: $1 (enter, delete, back)"; exit 1;; esac
    settle; echo ok ;;
  back) need_axe; read -r w h <<<"$(size)"; trace back
    ax gesture swipe-from-left-edge --screen-width "$w" --screen-height "$h"; settle; echo ok ;;
  background) need_axe; trace background; ax button home; sleep 2; launch; sleep 2; echo ok ;;
  network) echo "A simulator shares the Mac's network: run the offline persona on web or Android." ;;
  errors)
    since="$(cat "$STATE/errors-at" 2>/dev/null || echo $(( $(date +%s) - 300 )))"; now="$(date +%s)"
    found=""
    reports="$HOME/Library/Logs/DiagnosticReports"
    if [[ -d "$reports" && -f "$STATE/errors-mark" ]]; then
      while IFS= read -r f; do found+="CRASH REPORT: $f"$'\n'; done < <(find "$reports" -name '*.ips' -newer "$STATE/errors-mark" 2>/dev/null)
    fi
    echo "$now" >"$STATE/errors-at"; touch "$STATE/errors-mark"
    js="$(xcrun simctl spawn "$(udid)" log show --last "$(( now - since + 5 ))s" --style compact \
      --predicate 'subsystem == "com.facebook.react.log" AND messageType == error' 2>/dev/null | grep -v '^Timestamp' | tail -30 || true)"
    found+="$js"
    [[ -n "${found//[$'\n ']/}" ]] && echo "$found" || echo "no errors" ;;
  flow) python3 -I "$DIR/trace.py" flow "$(output_folder)/trace.jsonl" --app-id "$(bundle)" --platform ios ;;
  restore)
    u="$(udid)"
    xcrun simctl ui "$u" appearance light; xcrun simctl ui "$u" content_size large
    xcrun simctl ui "$u" increase_contrast disabled 2>/dev/null || true
    xcrun simctl spawn "$u" defaults write com.apple.Accessibility ReduceMotionEnabled -bool false || true
    echo "simulator restored" ;;
  *) sed -n '2,21p' "$0"; exit 1 ;;
esac
