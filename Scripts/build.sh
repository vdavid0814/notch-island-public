#!/bin/bash
# Builds build/NotchIsland.app from the SwiftPM product and signs it.
#
#   Scripts/build.sh                 debug build
#   CONFIG=release Scripts/build.sh  optimised build
#   SIGN_ID="Apple Development: …"   override the signing identity
#   NO_HARDENED=1                    a release build without the hardened runtime, for measuring:
#                                    sample, leaks, footprint, heap and vmmap need the task port,
#                                    which the runtime keeps to itself (make-dmg.sh refuses it)
#
# The bundle is assembled by hand (SwiftPM has no app-bundle product): binary, Info.plist, PkgInfo
# and, if Scripts/vendor-mediaremote.sh was run, the MediaRemote adapter under Resources/.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Scripts/developer-dir.sh"
CONFIG="${CONFIG:-debug}"
# A stable identity keeps TCC grants (Accessibility, Automation) across rebuilds: TCC keys them on
# the bundle id plus the signing identity, and an ad-hoc signature changes with every build.
# Default: the first Apple Development certificate in the keychain.
SIGN_ID="${SIGN_ID:-$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -1)}"

APP="$ROOT/build/NotchIsland.app"
ENTITLEMENTS="$ROOT/Support/NotchIsland.entitlements"
VENDOR="$ROOT/Vendor/MediaRemoteAdapter"

case "$CONFIG" in
  debug|release) ;;
  *) echo "error: CONFIG must be 'debug' or 'release' (got '$CONFIG')" >&2; exit 64 ;;
esac

cd "$ROOT"

echo "==> swift build -c $CONFIG"
xcrun swift build -c "$CONFIG" --product NotchIsland
xcrun swift build -c "$CONFIG" --product NotchIslandAgentHook
BIN_DIR="$(xcrun swift build -c "$CONFIG" --show-bin-path)"

echo "==> assembling ${APP#"$ROOT"/}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/NotchIsland" "$APP/Contents/MacOS/NotchIsland"
# What Claude Code's and Codex's hooks run while Permission Requests is on (Live Activities).
mkdir -p "$APP/Contents/Helpers"
cp "$BIN_DIR/NotchIslandAgentHook" "$APP/Contents/Helpers/NotchIslandAgentHook"
cp "$ROOT/Support/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
# What this build is; make-dmg.sh takes only a release.
/usr/libexec/PlistBuddy -c "Add :NIBuildConfiguration string $CONFIG" "$APP/Contents/Info.plist"
# Where diagnostics and bug reports go (About). Support/diagnostics-webhooks.json, written by
# Scripts/discord-setup.py, routes each kind to its channel; otherwise DIAGNOSTICS_WEBHOOK or the
# first line of Support/diagnostics-webhook.txt sends everything to one channel. Both files are
# git-ignored because the repository is public.
# `NO_REPORTS=1`: neither (measuring builds: the perf tools kill the app, and every relaunch after
# that sent a "Crash" report to Sentry).
CONFIG_JSON="$ROOT/Support/diagnostics-webhooks.json"
TELEMETRY_JSON="$ROOT/Support/telemetry.json"
if [[ "${NO_REPORTS:-}" == 1 ]]; then
  CONFIG_JSON=/nonexistent; TELEMETRY_JSON=/nonexistent; DIAGNOSTICS_WEBHOOK=""
fi
WEBHOOK="${DIAGNOSTICS_WEBHOOK:-}"
if [[ "${NO_REPORTS:-}" != 1 && -z "$WEBHOOK" && -f "$ROOT/Support/diagnostics-webhook.txt" ]]; then
  WEBHOOK="$(head -n 1 "$ROOT/Support/diagnostics-webhook.txt" | tr -d '[:space:]')"
fi
if [[ -f "$CONFIG_JSON" ]]; then
  plutil -insert NIDiagnosticsConfig -string "$(tr -d '\n' < "$CONFIG_JSON")" "$APP/Contents/Info.plist"
  echo "==> diagnostics: Discord channels from ${CONFIG_JSON#"$ROOT"/}"
elif [[ -n "$WEBHOOK" ]]; then
  /usr/libexec/PlistBuddy -c "Add :NIDiagnosticsWebhookURL string $WEBHOOK" "$APP/Contents/Info.plist"
  echo "==> diagnostics: one webhook (run Scripts/discord-setup.py for separate channels)"
else
  echo "    no diagnostics webhook: sending reports is disabled in this build"
fi
# Sentry and Mixpanel (crashes, errors, the health numbers; EU): Support/telemetry.json, git-ignored
# (Support/telemetry.example.json shows its keys). Without it the build sends no reports.
if [[ -f "$TELEMETRY_JSON" ]]; then
  /usr/libexec/PlistBuddy -c "Add :NITelemetry dict" "$APP/Contents/Info.plist"
  for key in sentryDSN mixpanelToken mixpanelHost; do
    value="$(/usr/bin/plutil -extract "$key" raw -o - "$TELEMETRY_JSON" 2>/dev/null || true)"
    [[ -n "$value" ]] && /usr/libexec/PlistBuddy -c "Add :NITelemetry:$key string $value" "$APP/Contents/Info.plist"
  done
  /usr/libexec/PlistBuddy -c "Add :NITelemetry:environment string $CONFIG" "$APP/Contents/Info.plist"
  echo "==> telemetry: Sentry and Mixpanel from ${TELEMETRY_JSON#"$ROOT"/}"
else
  echo "    no Support/telemetry.json: this build sends no diagnostics reports"
fi
# The fan helper's launchd job (Fan Control, MacBook Pro): registered from the bundle with
# SMAppService.daemon, so it lives at Contents/Library/LaunchDaemons and is sealed by the signature.
mkdir -p "$APP/Contents/Library/LaunchDaemons"
cp "$ROOT/Support/com.davidvarga.notchisland.fanhelper.plist" "$APP/Contents/Library/LaunchDaemons/"
# Icon Composer supplies the system appearances in Assets.car and the full-size fallback for the DMG.
xcrun actool "$ROOT/Support/AppIcon.icon" --compile "$APP/Contents/Resources" \
  --platform macosx --target-device mac --minimum-deployment-target 27.0 \
  --app-icon AppIcon --standalone-icon-behavior all \
  --output-partial-info-plist "$ROOT/build/AppIcon.plist" --output-format human-readable-text
# The energy log and the performance tests behind it: every build and download carries them.
cp "$ROOT/docs/ENERGY-LOG.md" "$ROOT/docs/PERFORMANCE-TESTS.md" "$APP/Contents/Resources/"
# The island photographed in each style and size, for Settings ▸ General (Scripts/settings-pictures.sh).
cp -R "$ROOT/Support/SettingsPictures" "$APP/Contents/Resources/SettingsPictures"
# The macOS default wallpaper's resting frame, dark and light: the previews' desktop on a Mac that
# has not downloaded its video (WallpaperSource.systemDefault).
cp -R "$ROOT/Support/Wallpapers" "$APP/Contents/Resources/Wallpapers"
# The licences of the code built into the app (the adapter brings its own, in its folder).
cp -R "$ROOT/Support/ThirdPartyLicenses" "$APP/Contents/Resources/ThirdPartyLicenses"

if [[ -d "$VENDOR" ]]; then
  REVISION="$(head -n 1 "$VENDOR/REVISION" 2>/dev/null || echo 'unknown revision')"
  echo "==> bundling MediaRemote adapter ($REVISION)"
  cp -R "$VENDOR" "$APP/Contents/Resources/MediaRemoteAdapter"
else
  echo "    no Vendor/MediaRemoteAdapter: Now Playing will use Music and Spotify only"
  echo "    (run Scripts/vendor-mediaremote.sh to add every player)"
fi

echo "==> signing"
if security find-identity -v -p codesigning | grep -qF "\"$SIGN_ID\""; then
  IDENTITY="$SIGN_ID"
else
  IDENTITY="-"
  cat >&2 <<WARN

  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!  Signing identity not found:
  !!    $SIGN_ID
  !!  Falling back to AD-HOC signing. macOS treats every ad-hoc build as a new
  !!  app, so Accessibility and Automation grants are LOST on each rebuild.
  !!  Set SIGN_ID to an identity from: security find-identity -v -p codesigning
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

WARN
fi

# A release is stripped before it is signed (the symbol table names the folders it was built in); the
# symbols are taken out into a dSYM first.
DSYM="$ROOT/build/NotchIsland.app.dSYM"
if [[ "$CONFIG" == release ]]; then
  if [[ "${NO_SYMBOLS:-}" != 1 ]]; then
    rm -rf "$DSYM"
    dsymutil "$APP/Contents/MacOS/NotchIsland" -o "$DSYM" 2>/dev/null && echo "==> symbols: ${DSYM#"$ROOT"/}"
  fi
  strip -S "$APP/Contents/MacOS/NotchIsland" "$APP/Contents/Helpers/NotchIslandAgentHook"
fi

# The hardened runtime, on releases; what the app needs under it is in the entitlements.
SIGN=(codesign --force --sign "$IDENTITY" --timestamp=none)
if [[ "$CONFIG" == release && "${NO_HARDENED:-}" != 1 ]]; then SIGN+=(--options runtime); fi

# Inside-out: nested frameworks first, then the bundle (whose seal covers them).
while IFS= read -r -d '' framework; do
  "${SIGN[@]}" "$framework"
done < <(find "$APP/Contents/Resources" -maxdepth 2 -name '*.framework' -type d -print0)
"${SIGN[@]}" "$APP/Contents/Helpers/NotchIslandAgentHook"
"${SIGN[@]}" --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --strict "$APP"

codesign -dv "$APP" 2>&1 | sed 's/^/    /'

# Symbols for Sentry: a release build's dSYM next to the app (made above), uploaded when sentry-cli and a token
# are there (SENTRY_AUTH_TOKEN, or `sentry-cli login --url https://de.sentry.io` once, which keeps it
# in ~/.sentryclirc; org and project from Support/telemetry.json), so crashes read as NotchIsland's
# functions and lines. `NO_SYMBOLS=1` skips both (measuring builds, A/B copies).
if [[ "$CONFIG" == release && "${NO_SYMBOLS:-}" != 1 ]]; then
  if [[ -d "$DSYM" && ( -n "${SENTRY_AUTH_TOKEN:-}" || -f "$HOME/.sentryclirc" ) && -f "$TELEMETRY_JSON" ]] \
     && command -v sentry-cli >/dev/null; then
    ORG="$(/usr/bin/plutil -extract sentryOrg raw -o - "$TELEMETRY_JSON" 2>/dev/null || true)"
    PROJECT="$(/usr/bin/plutil -extract sentryProject raw -o - "$TELEMETRY_JSON" 2>/dev/null || true)"
    URL="$(/usr/bin/plutil -extract sentryURL raw -o - "$TELEMETRY_JSON" 2>/dev/null || echo https://de.sentry.io)"
    if [[ -n "$ORG" && -n "$PROJECT" ]]; then
      sentry-cli --url "$URL" debug-files upload --org "$ORG" --project "$PROJECT" "$DSYM" \
        && echo "==> symbols uploaded to Sentry ($ORG/$PROJECT)"
    fi
  fi
fi
echo "==> built ${APP#"$ROOT"/}"
