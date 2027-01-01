#!/bin/bash
set -eu

# Stops an iOS Release build of com.aromemo.app that App Review would reject:
# no store billing key (P1-8) or no Sign in with Apple (P1-9), or one that could not read
# the App Store age range that Texas and California law asks for.
# Debug, Profile and device-test builds with another bundle ID are not checked.
# Never prints the key.

[[ "${CONFIGURATION:-}" == Release ]] || exit 0
[[ "${PRODUCT_BUNDLE_IDENTIFIER:-}" == com.aromemo.app ]] || exit 0

problems=0
problem() {
  echo "error: iOS Release: $1" >&2
  problems=1
}

# Flutter passes --dart-define values as comma-separated Base64.
billing_key=""
IFS=',' read -r -a defines <<< "${DART_DEFINES:-}"
for item in ${defines[@]+"${defines[@]}"}; do
  [[ -n "$item" ]] || continue
  decoded=$(printf '%s' "$item" | base64 --decode 2>/dev/null) || continue
  case "$decoded" in
    AROMEMO_RC_KEY=*) billing_key="${decoded#AROMEMO_RC_KEY=}" ;;
  esac
done
[[ "$billing_key" =~ ^appl_[a-zA-Z0-9_-]+$ ]] ||
  problem "Store billing is off. Build with --dart-define=AROMEMO_RC_KEY=<RevenueCat Apple public key, appl_...>."

entitlements="$SRCROOT/${CODE_SIGN_ENTITLEMENTS:-Runner/Runner.entitlements}"
if [[ ! -f "$entitlements" ]] || ! grep -q '<key>com.apple.developer.applesignin</key>' "$entitlements"; then
  problem "Sign in with Apple entitlement is missing (com.apple.developer.applesignin)."
fi

if [[ ! -f "$entitlements" ]] || ! grep -q '<key>com.apple.developer.declared-age-range</key>' "$entitlements"; then
  problem "Declared Age Range entitlement is missing (com.apple.developer.declared-age-range)."
fi

backend="$SRCROOT/../lib/core/auth/firebase_auth_backend.dart"
if [[ ! -f "$backend" ]] || ! grep -Eq 'appleSignInReady[[:space:]]*=[[:space:]]*true[[:space:]]*;' "$backend"; then
  problem "Sign in with Apple is still turned off in the app (firebase_auth_backend.dart)."
fi

exit "$problems"
