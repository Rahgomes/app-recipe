#!/usr/bin/env bash
# Explorer tester Android engine: emulator or phone connected through adb (USB or Wi-Fi).
#
#   device.sh setup <package> --persona <id>   # font, theme, contrast, app language, no animation
#   device.sh out <output>                    # where to save screenshots and the trace (default ./explorer)
#   device.sh open | relaunch                 # opens the app (relaunch = force-stop and open)
#   device.sh shot                            # screenshot NN.png + element list
#   device.sh elements                        # list: role, name, center x,y, warnings
#   device.sh tap X Y | swipe X1 Y1 X2 Y2 | type "..." | key enter|back|delete
#   device.sh scroll down|up
#   device.sh background                      # sends the app to the background and returns
#   device.sh network off|on
#   device.sh errors                          # crashes and JS errors since the last request
#   device.sh flow                            # turns this run's path into <output>/flow.yaml (Maestro)
#   device.sh restore                         # resets font, theme, contrast and animation
#
# Coordinates match the screenshot (actual device pixels). Requires adb and python3.
# Personas: personas.json (same file for every engine).
set -euo pipefail
STATE="${EXPLORER_STATE_ADB:-$HOME/.cache/explorer-adb}"
mkdir -p "$STATE"
DIR="$(cd "$(dirname "$0")" && pwd)"
a() { adb "${ADB_ARGS[@]}" "$@"; }
ADB_ARGS=()
[[ -n "${ANDROID_SERIAL:-}" ]] && ADB_ARGS=(-s "$ANDROID_SERIAL")
package_name() { cat "$STATE/pacote" 2>/dev/null || { echo "Run 'setup <package>' first." >&2; exit 1; }; }
output_folder() { local p; p="$(cat "$STATE/pasta" 2>/dev/null || echo ./explorer)"; mkdir -p "$p"; echo "$p"; }
settle() { sleep "${SETTLE:-1.2}"; }
trace() { python3 -I "$DIR/trace.py" log "$STATE" "$(output_folder)" "$@" || true; }

elements() {
  local i
  for i in 1 2 3; do  # the dump can come back empty while a screen is still opening
    a shell uiautomator dump /sdcard/explorer.xml >/dev/null 2>&1 && a exec-out cat /sdcard/explorer.xml | grep -q "<hierarchy" && break
    [[ $i -eq 3 ]] && { echo "(uiautomator did not respond; try again)"; return; }
    sleep 2
  done
  local density w h
  density="$(a shell wm density | grep -o '[0-9]*' | tail -1)"
  read -r w h <<<"$(a shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1 | tr x ' ')"
  a exec-out cat /sdcard/explorer.xml | python3 -I "$DIR/android_tree.py" "${density:-420}" "$STATE/elements.json" || true
  python3 -I "$DIR/trace.py" screen "$STATE" "$w" "$h" <"$STATE/elements.json" || true
}

cmd="${1:-}"; shift || true
case "$cmd" in
  setup)
    pkg="$1"; shift
    p="in-a-hurry"; [[ "${1:-}" == "--persona" ]] && p="$2"
    font=1.0 theme=light locale=en-US contrast=false hint=""
    while IFS='=' read -r k v; do
      case "$k" in font) font=$v;; theme) theme=$v;; locale) locale=$v;; contrast) contrast=$v;; hint) hint=$v;; esac
    done < <(python3 -I "$DIR/persona.py" android "$p")
    echo "$pkg" >"$STATE/pacote"; echo 0 >"$STATE/n"; rm -f "$STATE"/trace-n.json "$STATE"/screen.json
    a shell settings put system font_scale "$font"
    night=no; [[ "$theme" == "dark" ]] && night=yes
    a shell cmd uimode night "$night" >/dev/null
    a shell settings put secure high_text_contrast_enabled "$([[ "$contrast" == true ]] && echo 1 || echo 0)" || true
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do
      a shell settings put global "$k" 0; done
    a shell settings put secure autofill_service null || true
    a shell cmd locale set-app-locales "$pkg" --locales "$locale" 2>/dev/null \
      || echo "Warning: per-app language requires Android 13+; change the system language manually if needed."
    [[ -n "$hint" ]] && echo "Persona $p: $hint."
    echo "Ready: $pkg, persona $p (font $font, theme $theme, contrast $contrast, language $locale)" ;;
  out) mkdir -p "$1"; echo "$1" >"$STATE/pasta"; echo "0" >"$STATE/n"; rm -f "$STATE"/trace-n.json "$STATE"/screen.json "$1/trace.jsonl"; echo "Screenshots in $1" ;;
  open) a shell monkey -p "$(package_name)" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; settle; trace open; echo ok ;;
  relaunch) a shell am force-stop "$(package_name)"; a shell monkey -p "$(package_name)" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 3; trace relaunch; echo ok ;;
  shot)
    n=$(( $(cat "$STATE/n" 2>/dev/null || echo 0) + 1 )); echo "$n" >"$STATE/n"
    file_path="$(output_folder)/$(printf '%02d' "$n").png"
    a exec-out screencap -p >"$file_path"
    echo "screenshot: $file_path"; elements ;;
  elements) elements ;;
  tap) trace tap "$1" "$2"; a shell input tap "$1" "$2"; settle; echo ok ;;
  swipe) trace swipe "$1" "$2" "$3" "$4"; a shell input swipe "$1" "$2" "$3" "$4" 400; settle; echo ok ;;
  scroll)
    read -r w h <<<"$(a shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1 | tr x ' ')"
    trace scroll "${1:-down}"
    if [[ "${1:-down}" == "up" ]]; then a shell input swipe $((w/2)) $((h*3/10)) $((w/2)) $((h*7/10)) 400
    else a shell input swipe $((w/2)) $((h*7/10)) $((w/2)) $((h*3/10)) 400; fi
    settle; echo ok ;;
  type) trace type "$1"; t="${1// /%s}"; a shell input text "'${t//\'/}'"; settle; echo ok ;;
  key)
    trace key "$1"
    case "$1" in enter) k=KEYCODE_ENTER;; back) k=KEYCODE_BACK;; delete) k=KEYCODE_DEL;; *) k="$1";; esac
    a shell input keyevent "$k"; settle; echo ok ;;
  back) trace back; a shell input keyevent KEYCODE_BACK; settle; echo ok ;;
  background) trace background; a shell input keyevent KEYCODE_HOME; sleep 2; a shell monkey -p "$(package_name)" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 2; echo ok ;;
  network)
    trace network "$1"
    if [[ "$1" == "off" ]]; then a shell svc wifi disable; a shell svc data disable; else a shell svc wifi enable; a shell svc data enable; fi
    sleep 2; echo "network $1" ;;
  errors)
    out="$(a logcat -d -b crash 2>/dev/null; a logcat -d 'AndroidRuntime:E' 'ReactNativeJS:E' 'ReactNative:E' '*:S' 2>/dev/null)"
    a logcat -c 2>/dev/null || true
    grep -v '^--------- beginning' <<<"$out" | tail -40 || true
    [[ -z "$(grep -v '^--------- beginning' <<<"$out")" ]] && echo "no errors" ;;
  flow) python3 -I "$DIR/trace.py" flow "$(output_folder)/trace.jsonl" --app-id "$(package_name)" --platform android ;;
  restore)
    a shell settings put system font_scale 1.0
    a shell cmd uimode night no >/dev/null
    a shell settings put secure high_text_contrast_enabled 0 || true
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do
      a shell settings put global "$k" 1; done
    a shell svc wifi enable; a shell svc data enable; echo "device restored" ;;
  *) sed -n '2,19p' "$0"; exit 1 ;;
esac
