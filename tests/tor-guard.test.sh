#!/bin/bash
# shellcheck disable=SC2016  # the checks are strings run by eval
# Tests for Tor Guard and the Tor part of the lock profile. They use a made-up
# process list, so nothing real is closed:  bash tests/tor-guard.test.sh
# Set TOR_GUARD_TEST_BASH to a bash 3.2 to test like macOS.
set -u
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
SH=${TOR_GUARD_TEST_BASH:-bash}
export TOR_GUARD_FAKE="$T/fake"
mkdir -p "$TOR_GUARD_FAKE"

fails=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }

app() { # PATH BUNDLE_ID: a made-up Mac app
  mkdir -p "$T/$1/Contents/MacOS"
  printf '<plist><dict>\n<key>CFBundleIdentifier</key>\n<string>%s</string>\n</dict></plist>\n' "$2" \
    > "$T/$1/Contents/Info.plist"
}
app "Applications/Tor Browser.app" org.torproject.torbrowser
app "Downloads/Notes 2.app" org.torproject.torbrowseralpha
app "Applications/Firefox.app" org.mozilla.firefox
app "Applications/Monitor.app" com.example.monitor

ps_list() { printf '%s\n' "$@" > "$TOR_GUARD_FAKE/ps"; rm -f "$TOR_GUARD_FAKE/kills"; }
passes() { "$SH" lockdown/tor-guard --passes "$1" > "$T/log"; }
killed() { grep -qx -- "-$1 $2" "$TOR_GUARD_FAKE/kills" 2>/dev/null; }
untouched() { ! grep -q -- " $1\$" "$TOR_GUARD_FAKE/kills" 2>/dev/null; }

ps_list "  101 $T/Applications/Tor Browser.app/Contents/MacOS/firefox" \
  "  102 $T/Applications/Tor Browser.app/Contents/MacOS/Tor/tor" \
  "  103 $T/Downloads/Notes 2.app/Contents/MacOS/firefox" \
  "  104 /opt/homebrew/bin/tor" \
  "  105 tor" \
  "  106 /Users/me/Library/BraveSoftware/x/tor-0.4.8.10-darwin-brave-0" \
  "  107 /Applications/Orbot.app/Contents/MacOS/Orbot" \
  "  108 /opt/homebrew/bin/arti" \
  "  201 $T/Applications/Firefox.app/Contents/MacOS/firefox" \
  "  202 $T/Applications/Monitor.app/Contents/MacOS/Monitor" \
  "  203 /usr/sbin/cupsd" \
  "  204 /opt/homebrew/bin/torrent" \
  "  205 /Users/me/tor/editor" \
  "  206 /usr/bin/vim"
passes 1
check "Tor Browser is asked to quit" 'killed TERM 101'
check "its Tor program too" 'killed TERM 102'
check "a renamed Tor Browser is recognised" 'killed TERM 103'
check "Homebrew's tor" 'killed TERM 104'
check "tor without a path" 'killed TERM 105'
check "Brave's tor" 'killed TERM 106'
check "Orbot" 'killed TERM 107'
check "arti, the new Tor program" 'killed TERM 108'
for pid in 201 202 203 204 205 206; do
  check "process $pid, which isn't Tor, is left alone" "untouched $pid"
done
check "nothing is forced on the first pass" '! grep -q -- "-KILL" "$TOR_GUARD_FAKE/kills"'
check "it says so once, not once per process" '[ "$(wc -l < "$TOR_GUARD_FAKE/notes")" -eq 1 ]'
check "the log names what it closed" 'grep -q "Tor Browser.app" "$T/log"'

passes 2
check "what's still running on the next pass is forced" 'killed KILL 101'
check "Firefox still isn't" 'untouched 201'

ps_list "  201 $T/Applications/Firefox.app/Contents/MacOS/firefox"
passes 1
check "no Tor: nothing is closed" '[ ! -f "$TOR_GUARD_FAKE/kills" ]'

# --- The profile ------------------------------------------------------------
cp -R lockdown extension "$T/"
printf 'nsfw-blocker\n\n' | DRY_RUN=1 "$SH" "$T/lockdown/lockdown.sh" > /dev/null
printf 'nsfw-blocker\nabcdefghijklmnopabcdefghijklmnop\n' | (cp -R "$T/lockdown" "$T/extension" "$TOR_GUARD_FAKE/"; DRY_RUN=1 "$SH" "$TOR_GUARD_FAKE/lockdown/lockdown.sh") > /dev/null
check "the profile blocks Tor's site in every browser" 'python3 - "$T/lockdown/nsfw-blocker.mobileconfig" "$TOR_GUARD_FAKE/lockdown/nsfw-blocker.mobileconfig" <<"PY"
import plistlib, sys
for n, path in enumerate(sys.argv[1:]):
    parts = {p["PayloadType"]: p for p in plistlib.load(open(path, "rb"))["PayloadContent"]}
    assert "*://*.torproject.org/*" in parts["org.mozilla.firefox"]["WebsiteFilter"]["Block"]
    safari = parts["com.apple.familycontrols.contentfilter"]["filterBlacklist"]
    assert "https://www.torproject.org" in safari and "https://dist.torproject.org" in safari
    for b in ("com.google.Chrome", "org.chromium.Chromium", "com.brave.Browser", "com.microsoft.Edge"):
        assert "torproject.org" in parts[b]["URLBlocklist"], b
    edge = parts["com.microsoft.Edge"]
    assert ("reddit.com" in edge["URLBlocklist"]) == (n == 0)
    assert ("ExtensionInstallForcelist" in edge) == (n == 1)
    assert parts["com.brave.Browser"]["TorDisabled"] is True
PY'
check "the startup file is valid and runs the installed copy" 'python3 - lockdown/local.torguard.plist <<"PY"
import plistlib, sys
p = plistlib.load(open(sys.argv[1], "rb"))
assert p["Label"] == "local.torguard" and p["KeepAlive"] and p["RunAtLoad"]
assert p["ProgramArguments"][-1] == "/Library/Application Support/Tor Guard/tor-guard"
PY'

echo; if [ "$fails" -eq 0 ]; then echo "All passed."; else echo "$fails failed."; exit 1; fi
