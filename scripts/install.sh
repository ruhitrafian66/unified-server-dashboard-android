#!/usr/bin/env bash
# Build a signed release on this Mac and install it on phones connected over adb.
#
#   scripts/install.sh              # every connected phone
#   scripts/install.sh SERIAL ...   # only these (serials from `adb devices`)
#
# It builds the working tree, so it also serves to try a change before committing it.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

KEYSTORE=$HOME/.android/keystores/unified-dashboard-release.jks
KEYCHAIN_SERVICE=unified-dashboard-release-keystore

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { printf 'install: %s\n' "$*" >&2; exit 1; }

[ -f "$KEYSTORE" ] || die "release keystore missing: $KEYSTORE"
KS_PASS=$(security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" -w) \
  || die "keystore password not found in the Keychain ($KEYCHAIN_SERVICE)."

export JAVA_HOME=${JAVA_HOME:-$(/usr/libexec/java_home -v 21 2>/dev/null || /usr/libexec/java_home)}
SDK_DIR=$(sed -n 's/^sdk.dir=//p' local.properties 2>/dev/null || true)
SDK_DIR=${SDK_DIR:-${ANDROID_HOME:-$HOME/android-sdk}}
ADB=$SDK_DIR/platform-tools/adb
[ -x "$ADB" ] || die "adb not found under $SDK_DIR/platform-tools."

if [ $# -gt 0 ]; then
  PHONES=("$@")
else
  PHONES=($("$ADB" devices | awk 'NR > 1 && $2 == "device" { print $1 }'))
fi
[ ${#PHONES[@]} -gt 0 ] || die "no phone on adb (check the cable and USB debugging)."

# Commit count on master only ever grows, and Android refuses to install an older build.
VC=$(git rev-list --count HEAD)
say "Testing and building versionCode $VC ($(git rev-parse --short HEAD))"
RELEASE_KEYSTORE=$KEYSTORE RELEASE_KEYSTORE_PASSWORD=$KS_PASS RELEASE_KEY_ALIAS=release \
  ./gradlew -q :app:testDebugUnitTest :app:assembleRelease -PversionCode="$VC"
APK=app/build/outputs/apk/release/app-release.apk
[ -f "$APK" ] || die "signed APK not produced (is signing configured?)."

for phone in "${PHONES[@]}"; do
  say "Installing on $phone"
  "$ADB" -s "$phone" install -r "$APK"
done
