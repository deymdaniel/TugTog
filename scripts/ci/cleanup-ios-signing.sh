#!/usr/bin/env bash
# Cleans up ephemeral iOS signing artifacts created by setup-ios-signing.sh.
# Always exits 0 so it can safely run in `if: always()` CI steps.
set -uo pipefail

TMP_DIR="${RUNNER_TEMP:-/tmp}"

if [[ -f "${TMP_DIR}/ios_signing_keychain" ]]; then
  KEYCHAIN_PATH="$(cat "${TMP_DIR}/ios_signing_keychain")"
  security delete-keychain "$KEYCHAIN_PATH" 2>/dev/null || true
  rm -f "${TMP_DIR}/ios_signing_keychain"
fi

if [[ -f "${TMP_DIR}/ios_signing_profile" ]]; then
  PROFILE_PATH="$(cat "${TMP_DIR}/ios_signing_profile")"
  rm -f "$PROFILE_PATH" 2>/dev/null || true
  rm -f "${TMP_DIR}/ios_signing_profile"
fi

if [[ -f "${TMP_DIR}/ios_export_options_plist" ]]; then
  EXPORT_PLIST="$(cat "${TMP_DIR}/ios_export_options_plist")"
  rm -f "$EXPORT_PLIST" 2>/dev/null || true
  rm -f "${TMP_DIR}/ios_export_options_plist"
fi

rm -f "${TMP_DIR}/build_certificate.p12" \
      "${TMP_DIR}/build_profile.mobileprovision" \
      "${TMP_DIR}/build_profile.plist" 2>/dev/null || true

rm -rf "${HOME}/.appstoreconnect/private_keys" 2>/dev/null || true

echo "Cleaned up ephemeral iOS signing artifacts."
exit 0
