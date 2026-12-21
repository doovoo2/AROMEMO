#!/bin/bash
set -eu

[[ "$CONFIGURATION" == Release ]] || exit 0

fail() {
  echo "error: iOS Release AdMob App ID: $1 Check ios/Flutter/AdMob.local.xcconfig (AROMEMO_GAD_APP_ID)." >&2
  exit 1
}

id=${AROMEMO_GAD_APP_ID:-}
local_config="$SRCROOT/Flutter/AdMob.local.xcconfig"
[[ -n "$id" && -f "$local_config" ]] || fail "Missing local app ID."
[[ "$id" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ]] || fail "Invalid format. Expected ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY (digits only)."
[[ "$id" != ca-app-pub-3940256099942544~* ]] || fail "Google sample publisher is not allowed."

# Require the resolved setting to match a literal local assignment, even with Xcode overrides.
grep -Eq "^[[:space:]]*AROMEMO_GAD_APP_ID[[:space:]]*=[[:space:]]*$id[[:space:]]*(//.*)?$" "$local_config" ||
  fail "Build setting does not match the local app ID."
