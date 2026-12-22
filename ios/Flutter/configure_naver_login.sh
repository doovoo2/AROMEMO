#!/bin/bash
set -eu

# Reads naver.clientSecret from local ios/Flutter/Naver.local.properties
# and injects NidClientSecret into the built app Info.plist only.
# Never prints the secret value. Fails Release if missing/invalid;
# removes any stale NidClientSecret and disables Naver in Debug/Profile.

config="${CONFIGURATION:-Debug}"
props_file="${NAVER_LOCAL_PROPERTIES:-${SRCROOT:-}/Flutter/Naver.local.properties}"
built_plist="${BUILT_INFO_PLIST:-${TARGET_BUILD_DIR:-}/${INFOPLIST_PATH:-}}"

remove_naver_secret() {
  local target="$1"
  [[ -n "$target" && -f "$target" ]] || return 0
  plutil -remove NidClientSecret -- "$target" >/dev/null 2>&1 || true
}

handle_invalid() {
  local reason="$1"
  if [[ "$config" == "Release" ]]; then
    echo "error: iOS Release Naver Login: $reason Check ios/Flutter/Naver.local.properties (naver.clientSecret)." >&2
    exit 1
  fi
  remove_naver_secret "$built_plist"
  echo "warning: iOS $config Naver Login disabled: $reason" >&2
  exit 0
}

[[ -f "$props_file" ]] || handle_invalid "Missing Naver.local.properties."

found=0
secret=""
while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
  line="${raw_line%$'\r'}"
  if [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*[#!] ]]; then
    continue
  fi
  if [[ "$line" == *=* ]]; then
    key="${line%%=*}"
    key="${key#"${key%%[![:space:]]*}"}"
    key="${key%"${key##*[![:space:]]}"}"
    if [[ "$key" == "naver.clientSecret" ]]; then
      found=$((found + 1))
      secret="${line#*=}"
    fi
  fi
done < "$props_file"

[[ "$found" -eq 1 ]] || {
  if [[ "$found" -eq 0 ]]; then
    handle_invalid "Missing naver.clientSecret."
  else
    handle_invalid "Duplicate naver.clientSecret entries."
  fi
}

[[ -n "$secret" ]] || handle_invalid "Empty naver.clientSecret."
if [[ "$secret" =~ [[:space:]] ]]; then
  handle_invalid "Invalid naver.clientSecret format."
fi
if [[ "$secret" == *'$('* ]]; then
  handle_invalid "Unresolved build variable in naver.clientSecret."
fi

secret_lower=$(printf '%s' "$secret" | tr '[:upper:]' '[:lower:]')
case "$secret_lower" in
  replace_with*|your_*|change_me*|changeme*|placeholder*|example*|consumer_secret|naver_client_secret|\[*\]|\<*\>|값)
    handle_invalid "Example placeholder is not allowed for naver.clientSecret."
    ;;
esac

if [[ -z "$built_plist" || ! -f "$built_plist" ]]; then
  echo "error: iOS Naver Login: Missing built Info.plist." >&2
  exit 1
fi

plutil -replace NidClientSecret -string "$secret" -- "$built_plist" >/dev/null
