#!/usr/bin/env bash
# Configures an ephemeral macOS keychain, imports the signing .p12 certificate,
# installs the provisioning profile, and writes ExportOptions.plist.
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 ]]; then
  echo "Usage: $0 <bundle_id> <export_options_plist_path> [export_method]" >&2
  exit 1
fi

BUNDLE_ID="$1"
EXPORT_OPTIONS_PATH="$2"
EXPORT_METHOD="${3:-app-store-connect}"
TEAM_ID="${APPLE_TEAM_ID:-S7728ZJ3CZ}"

: "${IOS_BUILD_CERTIFICATE_BASE64:?Missing IOS_BUILD_CERTIFICATE_BASE64}"
: "${IOS_P12_PASSWORD:?Missing IOS_P12_PASSWORD}"
: "${IOS_PROVISIONING_PROFILE_BASE64:?Missing IOS_PROVISIONING_PROFILE_BASE64}"

TMP_DIR="${RUNNER_TEMP:-/tmp}"
KEYCHAIN_PATH="${TMP_DIR}/build.keychain-db"
CERT_PATH="${TMP_DIR}/build_certificate.p12"
PROFILE_TMP_PATH="${TMP_DIR}/build_profile.mobileprovision"
PROFILE_DECODED_PLIST="${TMP_DIR}/build_profile.plist"
KEYCHAIN_PASSWORD="${KEYCHAIN_PASSWORD:-$(openssl rand -base64 32)}"

# Record paths for cleanup-ios-signing.sh
echo "$KEYCHAIN_PATH" > "${TMP_DIR}/ios_signing_keychain"
echo "$EXPORT_OPTIONS_PATH" > "${TMP_DIR}/ios_export_options_plist"

# Decode certificate and provisioning profile
echo -n "$IOS_BUILD_CERTIFICATE_BASE64" | base64 --decode --output "$CERT_PATH"
echo -n "$IOS_PROVISIONING_PROFILE_BASE64" | base64 --decode --output "$PROFILE_TMP_PATH"

# Create ephemeral keychain
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"

# Import certificate and grant codesign access
security import "$CERT_PATH" -P "$IOS_P12_PASSWORD" -A -t cert -f pkcs12 -k "$KEYCHAIN_PATH"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security list-keychains -d user -s "$KEYCHAIN_PATH" login.keychain-db

# Decode profile metadata and install by UUID
security cms -D -i "$PROFILE_TMP_PATH" > "$PROFILE_DECODED_PLIST"
PROFILE_UUID=$(/usr/libexec/PlistBuddy -c "Print UUID" "$PROFILE_DECODED_PLIST")
PROFILE_NAME=$(/usr/libexec/PlistBuddy -c "Print Name" "$PROFILE_DECODED_PLIST")

PROFILES_DIR="${HOME}/Library/MobileDevice/Provisioning Profiles"
mkdir -p "$PROFILES_DIR"
INSTALLED_PROFILE_PATH="${PROFILES_DIR}/${PROFILE_UUID}.mobileprovision"
cp "$PROFILE_TMP_PATH" "$INSTALLED_PROFILE_PATH"
echo "$INSTALLED_PROFILE_PATH" > "${TMP_DIR}/ios_signing_profile"

# Remove decoded cert/profile immediately after import
rm -f "$CERT_PATH" "$PROFILE_TMP_PATH" "$PROFILE_DECODED_PLIST"

# Generate ExportOptions.plist
cat > "$EXPORT_OPTIONS_PATH" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>${EXPORT_METHOD}</string>
  <key>signingStyle</key>
  <string>manual</string>
  <key>teamID</key>
  <string>${TEAM_ID}</string>
  <key>uploadSymbols</key>
  <true/>
  <key>compileBitcode</key>
  <false/>
  <key>provisioningProfiles</key>
  <dict>
    <key>${BUNDLE_ID}</key>
    <string>${PROFILE_NAME}</string>
  </dict>
</dict>
</plist>
PLIST

echo "Configured iOS signing for ${BUNDLE_ID} using profile '${PROFILE_NAME}' (${PROFILE_UUID})."
