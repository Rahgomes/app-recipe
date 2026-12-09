#!/usr/bin/env bash
# Reports whether changes since the last build can go over the air (EAS Update) or need a new build.
#
#   ota-or-build.sh --check              only reports (does not publish)
#   ota-or-build.sh "short message"      checks and publishes over the air to channel $CHANNEL
#
# Convention: each build commit gets a tag <prefix>-<n>, e.g.:
#   git tag preview-build-12 && git push origin preview-build-12
#
# Configure through the variables below (or export them before calling).
# The Expo token comes from the environment (EXPO_TOKEN); this script never prints it.
set -euo pipefail

APP_DIR="${APP_DIR:-apps/mobile}"          # Expo app folder inside the repo
TAG_PREFIX="${TAG_PREFIX:-${TAG_PREFIXO:-preview-build}}" # tag prefix of the last build
CHANNEL="${CHANNEL:-${CANAL:-preview}}"                  # EAS Update channel/branch
BRANCH="${BRANCH:-${RAMO:-main}}"                        # branch to publish from
PLATFORM="${PLATFORM:-${PLATAFORMA:-android}}"
# Text required in the exported bundle (e.g.: a public ID for the right environment). Empty = no check.
BUNDLE_MUST_CONTAIN="${BUNDLE_MUST_CONTAIN:-${CONFERIR_NO_PACOTE:-}}"

# Paths included in the binary: changing any of them requires a new build to reach the phone.
NATIVE="^(${APP_DIR}/(package\.json|app\.json|app\.config\.(ts|js)|eas\.json|google-services\.json|GoogleService-Info\.plist|android/.*|ios/.*|assets/images/(icon|adaptive-icon|android-icon-[a-z]+|splash)[^/]*\.png)|pnpm-lock\.yaml|package-lock\.json|yarn\.lock)$"

[ "$(git branch --show-current)" = "$BRANCH" ] || { echo "ERROR: publish from branch $BRANCH"; exit 1; }
git fetch -q origin
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "ERROR: uncommitted changes"; exit 1; }
[ "$(git rev-parse HEAD)" = "$(git rev-parse "origin/$BRANCH")" ] || { echo "ERROR: HEAD differs from origin/$BRANCH (push or pull needed)"; exit 1; }

# TAG_PREFIX may list several prefixes ("android-build ios-build"): the guard checks against each
# store's last build. JS_ONLY_PKG=<package> allows exactly one native-looking change: adding that
# package line to the app's package.json (plus the lockfile), when tools/js-only-check.mjs proves
# the package ships no native code.
for PREFIX in $TAG_PREFIX; do
  BASE=$(git tag -l "${PREFIX}-*" --sort=-version:refname | head -1)
  [ -n "$BASE" ] || { echo "ERROR: no tag ${PREFIX}-*; tag the last build commit"; exit 1; }
  CHANGED=$(git diff --name-only "$BASE" HEAD | grep -E "$NATIVE" || true)
  if [ -n "$CHANGED" ] && [ -n "${JS_ONLY_PKG:-}" ]; then
    OTHER=$(echo "$CHANGED" | grep -vxE "${APP_DIR}/package\.json|pnpm-lock\.yaml|package-lock\.json|yarn\.lock" || true)
    LINES=$(git diff -U0 "$BASE" HEAD -- "${APP_DIR}/package.json" | grep -E '^[+-][^+-]' || true)
    BASE_PKG=$(mktemp); git show "$BASE:${APP_DIR}/package.json" > "$BASE_PKG"
    if [ -z "$OTHER" ] && [ "$(echo "$LINES" | wc -l)" = 1 ] && echo "$LINES" | grep -qE "^\+ *\"${JS_ONLY_PKG}\":" \
      && node "$(dirname "$(readlink -f "$0")")/js-only-check.mjs" "$JS_ONLY_PKG" "$APP_DIR" "$BASE_PKG"; then
      rm -f "$BASE_PKG"; echo "JS_ONLY_PKG=$JS_ONLY_PKG accepted since $BASE"; CHANGED=""
    else
      rm -f "$BASE_PKG"; echo "ERROR: JS_ONLY_PKG=$JS_ONLY_PKG does not cover the change (other native change, or the package has native code)"; exit 2
    fi
  fi
  if [ -n "$CHANGED" ]; then
    echo "BUILD REQUIRED: native changes since $BASE:"
    echo "$CHANGED" | sed 's/^/  /'
    exit 2
  fi
  echo "OTA OK: only JS changed since $BASE ($(git diff --name-only "$BASE" HEAD -- "$APP_DIR" | wc -l) files in the app)"
done
case "${1:-}" in --check|--checar) exit 0 ;; esac

MSG="${1:?usage: ota-or-build.sh \"message\" | --check}"
[ -n "${EXPO_TOKEN:-}" ] || { echo "ERROR: EXPO_TOKEN is not in the environment (source your secrets file)"; exit 1; }
SHA=$(git rev-parse --short HEAD)

cd "$APP_DIR"
rm -rf dist
npx expo export -p "$PLATFORM" --output-dir dist >/dev/null || { echo "ERROR: export failed"; exit 1; }
if [ -n "$BUNDLE_MUST_CONTAIN" ]; then
  grep -rqa -- "$BUNDLE_MUST_CONTAIN" dist || { echo "ERROR: '$BUNDLE_MUST_CONTAIN' missing from bundle (wrong environment?)"; exit 1; }
  echo "Bundle checked"
fi
# DRY_RUN=1: export and check everything, publish nothing (rehearsal before a risky update).
[ "${DRY_RUN:-}" = 1 ] && { echo "DRY_RUN=1: not published"; exit 0; }
npx eas-cli update --branch "$CHANNEL" --platform "$PLATFORM" --skip-bundler --input-dir dist \
  --message "$MSG ($SHA)" --non-interactive 2>&1 | grep -vi token
