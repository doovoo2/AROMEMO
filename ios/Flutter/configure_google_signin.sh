#!/bin/bash
set -eu

# Reads CLIENT_ID and REVERSED_CLIENT_ID from local ios/Runner/GoogleService-Info.plist
# and injects GIDClientID + Google Sign-In URL scheme into the built app Info.plist.
# Never prints client ID values. Fails Release if missing/invalid; disables Google in Debug/Profile.

plist_buddy="/usr/libexec/PlistBuddy"
config="${CONFIGURATION:-Debug}"
google_plist="${GOOGLE_SERVICE_INFO_PLIST:-${SRCROOT:-}/Runner/GoogleService-Info.plist}"
built_plist="${BUILT_INFO_PLIST:-${TARGET_BUILD_DIR:-}/${INFOPLIST_PATH:-}}"
expected_bundle_id="${EXPECTED_BUNDLE_ID-${PRODUCT_BUNDLE_IDENTIFIER:-}}"

remove_google_entries() {
  local target="$1"
  [[ -n "$target" && -f "$target" ]] || return 0
  "$plist_buddy" -c "Delete :GIDClientID" "$target" >/dev/null 2>&1 || true
  local idx=0
  while "$plist_buddy" -c "Print :CFBundleURLTypes:$idx" "$target" >/dev/null 2>&1; do
    local name
    name=$("$plist_buddy" -c "Print :CFBundleURLTypes:$idx:CFBundleURLName" "$target" 2>/dev/null || true)
    if [[ "$name" == "com.aromemo.google-signin" ]]; then
      "$plist_buddy" -c "Delete :CFBundleURLTypes:$idx" "$target" >/dev/null 2>&1
      continue
    fi
    idx=$((idx + 1))
  done
}

handle_invalid() {
  local reason="$1"
  if [[ "$config" == "Release" ]]; then
    echo "error: iOS Release Google Sign-In: $reason Check ios/Runner/GoogleService-Info.plist (CLIENT_ID / REVERSED_CLIENT_ID)." >&2
    exit 1
  fi
  remove_google_entries "$built_plist"
  echo "warning: iOS $config Google Sign-In disabled: $reason" >&2
  exit 0
}

[[ -f "$google_plist" ]] || handle_invalid "Missing GoogleService-Info.plist."

client_id=$("$plist_buddy" -c "Print :CLIENT_ID" "$google_plist" 2>/dev/null || true)
reversed_client_id=$("$plist_buddy" -c "Print :REVERSED_CLIENT_ID" "$google_plist" 2>/dev/null || true)
bundle_id=$("$plist_buddy" -c "Print :BUNDLE_ID" "$google_plist" 2>/dev/null || true)

[[ -n "$client_id" ]] || handle_invalid "Missing CLIENT_ID."
[[ -n "$reversed_client_id" ]] || handle_invalid "Missing REVERSED_CLIENT_ID."
[[ "$client_id" =~ ^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$ ]] ||
  handle_invalid "Invalid CLIENT_ID format."
[[ "$reversed_client_id" =~ ^com\.googleusercontent\.apps\.[0-9]+-[A-Za-z0-9_-]+$ ]] ||
  handle_invalid "Invalid REVERSED_CLIENT_ID format."

IFS='.' read -ra parts <<< "$client_id"
expected_reversed=""
for ((i = ${#parts[@]} - 1; i >= 0; i--)); do
  expected_reversed+="${expected_reversed:+.}${parts[i]}"
done

reversed_lower=$(printf '%s' "$reversed_client_id" | tr '[:upper:]' '[:lower:]')
expected_lower=$(printf '%s' "$expected_reversed" | tr '[:upper:]' '[:lower:]')
[[ "$reversed_lower" == "$expected_lower" ]] ||
  handle_invalid "REVERSED_CLIENT_ID does not match CLIENT_ID."

if [[ -n "$expected_bundle_id" ]]; then
  [[ "$bundle_id" == "$expected_bundle_id" ]] ||
    handle_invalid "BUNDLE_ID does not match PRODUCT_BUNDLE_IDENTIFIER."
fi

if [[ -z "$built_plist" || ! -f "$built_plist" ]]; then
  echo "error: iOS Google Sign-In: Missing built Info.plist." >&2
  exit 1
fi

remove_google_entries "$built_plist"

"$plist_buddy" -c "Add :GIDClientID string $client_id" "$built_plist" >/dev/null
if ! "$plist_buddy" -c "Print :CFBundleURLTypes" "$built_plist" >/dev/null 2>&1; then
  "$plist_buddy" -c "Add :CFBundleURLTypes array" "$built_plist" >/dev/null
fi

idx=0
while "$plist_buddy" -c "Print :CFBundleURLTypes:$idx" "$built_plist" >/dev/null 2>&1; do
  idx=$((idx + 1))
done

"$plist_buddy" -c "Add :CFBundleURLTypes:$idx dict" "$built_plist" >/dev/null
"$plist_buddy" -c "Add :CFBundleURLTypes:$idx:CFBundleTypeRole string Editor" "$built_plist" >/dev/null
"$plist_buddy" -c "Add :CFBundleURLTypes:$idx:CFBundleURLName string com.aromemo.google-signin" "$built_plist" >/dev/null
"$plist_buddy" -c "Add :CFBundleURLTypes:$idx:CFBundleURLSchemes array" "$built_plist" >/dev/null
"$plist_buddy" -c "Add :CFBundleURLTypes:$idx:CFBundleURLSchemes:0 string $reversed_client_id" "$built_plist" >/dev/null
