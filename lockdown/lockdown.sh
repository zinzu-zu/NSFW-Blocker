#!/bin/bash
# NSFW Blocker lock-down for macOS.
# Run from Terminal:  sudo bash lockdown.sh
# Builds one configuration profile that force-installs the extension in
# Firefox (and Edge, if published there), blocks Reddit, Instagram and
# Facebook in Safari and the other Chromium browsers, blocks Tor's site in all
# of them, and turns off extra profiles. It also installs Tor Guard, a small
# background job that closes Tor whenever it runs. Firefox keeps its private windows, with the extension
# running in them; the other browsers lose theirs. DNS settings are left alone.
# System Settings only removes the profile with an administrator password and the
# profile's removal password, which removal-lock.sh gives you after you type
# words or wait. Terminal can still remove it without that one.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
LIB="/Library/Application Support/nsfw-blocker"
OUT="$HERE/nsfw-blocker.mobileconfig"
PROFILE_UUID="$(uuidgen)"
FF_ID="reddit-nsfw-blocker@self-hosted"
# Where Tor is downloaded: its own site and its two official mirrors.
TOR_SITES="torproject.org tor.eff.org tor.calyxinstitute.org"

if [[ $EUID -ne 0 && -z "${DRY_RUN:-}" ]]; then
  echo "Run this with sudo:  sudo bash \"$0\""; exit 1
fi

# --- Firefox: listed add-on on addons.mozilla.org, or a self-signed .xpi ---
# shellcheck source=newest-xpi.sh
. "$HERE/newest-xpi.sh"
XPI="$(newest_xpi "$ROOT")"
read -r -p "Firefox add-on slug on addons.mozilla.org (Enter to use the signed .xpi in the blocker folder): " SLUG
if [[ -n "$SLUG" && ! "$SLUG" =~ ^[A-Za-z0-9_-]{1,100}$ ]]; then
  echo "That doesn't look like an add-on name (letters, numbers, - and _ only)."; exit 1
fi
if [[ -n "$SLUG" ]]; then
  FF_URL="https://addons.mozilla.org/firefox/downloads/latest/$SLUG/latest.xpi"
elif [[ -n "$XPI" ]]; then
  echo "Using $(basename "$XPI") (version $(xpi_version "$XPI"))."
  if [[ -z "${DRY_RUN:-}" ]]; then
    mkdir -p "$LIB"; cp "$XPI" "$LIB/nsfw-blocker.xpi"; chown -R root:wheel "$LIB"; chmod -R go-w "$LIB"
  fi
  FF_URL="file:///Library/Application%20Support/nsfw-blocker/nsfw-blocker.xpi"
else
  echo "No slug, and no add-on signed by Mozilla (.xpi) in $ROOT. See step 1 in the README."; exit 1
fi

# --- Chromium browsers ---
# Chrome, Brave and Chromium only force-install extensions from the paid Chrome
# Web Store on a Mac that isn't MDM-managed, so they get Reddit blocked outright
# instead. Edge can force-install from Microsoft's free Edge Add-ons store.
read -r -p "Edge Add-ons extension ID (Enter to skip and block Reddit in Edge too): " EDGE_ID
# Instagram and Facebook are always blocked there too (owner's choice,
# 2026-11-27), so their feeds only open in Firefox, where the extension hides
# them. messenger.com stays open in every browser.
TOR_STRINGS="" TOR_PATTERNS=""
for site in $TOR_SITES; do
  TOR_STRINGS+="<string>$site</string>"
  TOR_PATTERNS+="<string>*://*.$site/*</string>"
done
BLOCK_REDDIT="<key>URLBlocklist</key><array><string>reddit.com</string><string>redd.it</string><string>redditmedia.com</string><string>instagram.com</string><string>facebook.com</string>$TOR_STRINGS</array>"
if [[ -n "$EDGE_ID" && ! "$EDGE_ID" =~ ^[a-p]{32}$ ]]; then
  echo "That doesn't look like an extension ID (32 letters a-p)."; exit 1
fi
if [[ -n "$EDGE_ID" ]]; then
  EDGE_EXTRA="<key>ExtensionInstallForcelist</key><array><string>$EDGE_ID;https://edge.microsoft.com/extensionwebstorebase/v1/crx</string></array><key>URLBlocklist</key><array>$TOR_STRINGS</array>"
else
  EDGE_EXTRA="$BLOCK_REDDIT"
fi

# --- Removal password ---
# shellcheck source=removal-lock.sh
. "$HERE/removal-lock.sh"
if [[ -n "${DRY_RUN:-}" ]]; then
  RL_PASSWORD="dry-run-only"
else
  OLD_PASSWORD="$(rl_last_password)"  # the installed profile's, empty the first time
  rl_prepare
  cp "$HERE/removal-lock.sh" "$HERE/words.txt" "$RL_LIB/"
  chown -R root:wheel "$RL_LIB"; chmod 755 "$RL_LIB"
  chmod 644 "$RL_LIB/removal-lock.sh" "$RL_LIB/words.txt"
  # The profile holds the password, so it's written where only you can read it,
  # and it moves to the root-only folder once it's installed. The one an earlier
  # version left here has no password, so it goes too.
  if [[ -f "$OUT" ]]; then
    mkdir -p "$ROOT/to_delete"
    mv "$OUT" "$ROOT/to_delete/nsfw-blocker-$(date +%Y-%m-%d-%H%M%S).mobileconfig"
  fi
  OUT="$(mktemp -d /private/tmp/nsfw-blocker.XXXXXX)/nsfw-blocker.mobileconfig"
  umask 077
fi

u() { uuidgen; }

# --- Safari ---
# Safari can't run the extension under lock, so Reddit is blocked there
# outright, like in Chrome. Apple's content filter (the one Screen Time uses)
# also blocks adult sites it recognises and turns off Safari's private
# windows; Firefox's private windows stay. The adult media hosts come from the
# extension's rules.json, so the two lists can't drift apart.
# The old key names (filterBlacklist, whitelistEnabled) are used on purpose:
# Apple renamed them in macOS 15.2, but the old ones still work on every
# version and the new ones are reported to block less reliably.
SAFARI_DOMAINS="reddit.com redd.it redditmedia.com instagram.com facebook.com $TOR_SITES"
RULES="$ROOT/extension/rules.json"
if [[ -f "$RULES" ]]; then
  SAFARI_DOMAINS="$SAFARI_DOMAINS $(sed -n '/"requestDomains"/,/]/p' "$RULES" | grep -oE '"[a-z0-9.-]+\.[a-z0-9-]+"' | tr -d '"' | sort -u | tr '\n' ' ')"
fi
safari_urls() {
  local d sub
  for d in $SAFARI_DOMAINS; do
    for sub in "" "www."; do
      printf '<string>https://%s%s</string><string>http://%s%s</string>' "$sub" "$d" "$sub" "$d"
    done
  done
  for sub in old new np i sh; do
    printf '<string>https://%s.reddit.com</string>' "$sub"
  done
  for sub in m web mbasic touch; do
    printf '<string>https://%s.facebook.com</string>' "$sub"
  done
  for sub in dist archive; do
    printf '<string>https://%s.torproject.org</string>' "$sub"
  done
}

chromium_payload() { # domain, private-key, add-profile-key, extra
  cat <<P
    <dict>
      <key>PayloadType</key><string>$1</string>
      <key>PayloadIdentifier</key><string>local.redditnsfwblocker.$1</string>
      <key>PayloadUUID</key><string>$(u)</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>$2</key><integer>1</integer>
      <key>BrowserGuestModeEnabled</key><false/>
      <key>$3</key><false/>
      $4
    </dict>
P
}

cat > "$OUT" <<EOF2
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>PayloadDisplayName</key><string>NSFW Blocker</string>
  <key>PayloadDescription</key><string>Keeps the NSFW Blocker installed in every browser.</string>
  <!-- The identifier keeps the old name, so this profile replaces the one
       installed before the rename instead of adding a second lock. -->
  <key>PayloadIdentifier</key><string>local.redditnsfwblocker</string>
  <key>PayloadUUID</key><string>$PROFILE_UUID</string>
  <key>PayloadType</key><string>Configuration</string>
  <key>PayloadScope</key><string>System</string>
  <key>PayloadVersion</key><integer>1</integer>
  <key>PayloadRemovalDisallowed</key><true/>
  <key>HasRemovalPasscode</key><true/>
  <key>PayloadContent</key>
  <array>
    <dict>
      <key>PayloadType</key><string>com.apple.profileRemovalPassword</string>
      <key>PayloadIdentifier</key><string>local.redditnsfwblocker.removalpassword</string>
      <key>PayloadUUID</key><string>$(u)</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>RemovalPassword</key><string>$RL_PASSWORD</string>
    </dict>
    <dict>
      <key>PayloadType</key><string>org.mozilla.firefox</string>
      <key>PayloadIdentifier</key><string>local.redditnsfwblocker.firefox</string>
      <key>PayloadUUID</key><string>$(u)</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>EnterprisePoliciesEnabled</key><true/>
      <key>ExtensionSettings</key>
      <dict>
        <key>$FF_ID</key>
        <dict>
          <key>installation_mode</key><string>force_installed</string>
          <key>install_url</key><string>$FF_URL</string>
          <key>private_browsing</key><true/>
        </dict>
      </dict>
      <key>WebsiteFilter</key><dict><key>Block</key><array>$TOR_PATTERNS</array></dict>
      <key>DisableSafeMode</key><true/>
      <key>BlockAboutProfiles</key><true/>
      <key>BlockAboutConfig</key><true/>
      <key>DisableDeveloperTools</key><true/>
    </dict>
    <dict>
      <key>PayloadType</key><string>com.apple.familycontrols.contentfilter</string>
      <key>PayloadIdentifier</key><string>local.redditnsfwblocker.safari</string>
      <key>PayloadUUID</key><string>$(u)</string>
      <key>PayloadVersion</key><integer>1</integer>
      <key>restrictWeb</key><true/>
      <key>useContentFilter</key><true/>
      <key>whitelistEnabled</key><false/>
      <key>filterBlacklist</key><array>$(safari_urls)</array>
    </dict>
$(chromium_payload com.google.Chrome IncognitoModeAvailability BrowserAddPersonEnabled "$BLOCK_REDDIT")
$(chromium_payload org.chromium.Chromium IncognitoModeAvailability BrowserAddPersonEnabled "$BLOCK_REDDIT")
$(chromium_payload com.brave.Browser IncognitoModeAvailability BrowserAddPersonEnabled "<key>TorDisabled</key><true/>$BLOCK_REDDIT")
$(chromium_payload com.microsoft.Edge InPrivateModeAvailability BrowserAddProfileEnabled "$EDGE_EXTRA")
  </array>
</dict>
</plist>
EOF2

if command -v plutil >/dev/null; then plutil -lint "$OUT"; fi

# --- Tor Guard ---
# The profile can't stop an app from running, so a background job owned by root
# closes Tor instead. Running this again replaces it with the version here.
if [[ -z "${DRY_RUN:-}" ]]; then
  GUARD="/Library/Application Support/Tor Guard"
  GUARD_JOB="/Library/LaunchDaemons/local.torguard.plist"
  launchctl bootout system/local.torguard 2>/dev/null || true
  mkdir -p "$GUARD"
  cp "$HERE/tor-guard" "$GUARD/tor-guard"
  cp "$HERE/local.torguard.plist" "$GUARD_JOB"
  chown -R root:wheel "$GUARD"; chown root:wheel "$GUARD_JOB"
  chmod 755 "$GUARD" "$GUARD/tor-guard"; chmod 644 "$GUARD_JOB"
  # Right after stopping the old one, macOS can refuse for a moment.
  for try in 1 2 3 4 5; do
    if launchctl bootstrap system "$GUARD_JOB" 2>/dev/null; then break; fi
    [[ "$try" -lt 5 ]] || { echo "Tor Guard didn't start. Run this again."; exit 1; }
    sleep 1
  done
  echo "Tor Guard is on: Tor closes whenever it's opened on this Mac."
fi
if [[ -n "${DRY_RUN:-}" ]]; then echo "Profile written to $OUT"; exit 0; fi
echo
echo "Opening the profile now. Go to System Settings > General > Device Management"
echo "(or Privacy & Security > Profiles), double-click NSFW Blocker, and Install."
chown -R "${SUDO_USER:-root}" "$(dirname "$OUT")"
rl_install "$OUT" "$PROFILE_UUID" "$OLD_PASSWORD"
