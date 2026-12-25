#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval
# Tests for the profile's removal password, with a made-up macOS: nothing real
# is installed or removed.  bash tests/removal-lock.test.sh
# Set REMOVAL_LOCK_TEST_BASH to a bash 3.2 to test like macOS.
set -u
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
SH=${REMOVAL_LOCK_TEST_BASH:-bash}
export FAKE="$T" RL_LIB="$T/lib"
mkdir -p "$T/bin" "$RL_LIB"
cp lockdown/words.txt "$RL_LIB/"

# The made-up macOS: "installed" holds the profile that's installed. Opening a
# profile installs it, unless the file "refuse" exists.
cat > "$T/bin/profiles" <<'E'
#!/bin/bash
case $1 in
  remove) echo "$*" >> "$FAKE/removed"; rm -f "$FAKE/installed" ;;
  *) cat "$FAKE/installed" 2>/dev/null; exit 0 ;;
esac
E
cat > "$T/bin/open" <<'E'
#!/bin/bash
[ -f "$FAKE/refuse" ] || cp "$1" "$FAKE/installed"
E
# Macs have uuidgen; some Linux machines don't.
command -v uuidgen > /dev/null || printf '#!/bin/bash\ncat /proc/sys/kernel/random/uuid\n' > "$T/bin/uuidgen"
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH"

fails=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
# lib CODE: runs it the way lockdown.sh does, with its strict settings
lib() { "$SH" -c "set -euo pipefail; . lockdown/removal-lock.sh; RL_INSTALL_CHECKS=2; $1" > "$T/out" 2>&1; }
said() { grep -q -- "$1" "$T/out"; }
state() { grep -qx "$1" "$RL_LIB/private/state"; }
passwords() { grep -c . "$RL_LIB/private/passwords"; }
last() { tail -n 1 "$RL_LIB/private/passwords" | cut -d' ' -f2; }
fresh() { rm -rf "$RL_LIB/private" "$T/installed" "$T/removed" "$T/refuse"; }

# --- How much it costs --------------------------------------------------------
for good in "24h 24h" "1H 1h" "168h 168h" "030 30" "5 5" "300 300" "08h 8h"; do
  check "a price of ${good% *} is ${good#* }" '[ "$(. lockdown/removal-lock.sh; rl_price "${good% *}")" = "${good#* }" ]'
done
for bad in 0 4 301 0h 169h h abc "" -5 1.5h; do
  check "a price of \"$bad\" is refused" '! (. lockdown/removal-lock.sh; rl_price "$bad")'
done

# --- Making the password ------------------------------------------------------
lib 'rl_main' < /dev/null
check "without a password there's nothing to get" 'said "no removal password yet"'
lib 'rl_prepare; echo "made=$RL_PASSWORD"' <<< $'nonsense\n48h'
check "it asks again after a wrong answer" 'said "like 48h for hours"'
check "the password is made and kept" 'said "made=$(last)" && [[ "$(last)" =~ ^[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}$ ]]'
check "the choice is kept" 'state price=48h && state revealed=0'
check "only root can read it" '[ -z "$(find "$RL_LIB/private" -perm /077)" ]'
first=$(last)
lib 'rl_prepare; echo "made=$RL_PASSWORD"' <<< 5
check "running it again keeps the password" 'said "made=$first" && [ "$(passwords)" = 1 ]'
check "and can't make it cheaper" 'state price=48h'

# --- Waiting ------------------------------------------------------------------
lib 'RL_NOW=1000000; rl_main' <<< n
check "saying no starts nothing" 'state unlock_at=0'
lib 'RL_NOW=1000000; rl_main' <<< y
check "saying yes starts the wait" 'state unlock_at=1172800 && ! said "$first"'
lib 'RL_NOW=1172799; rl_main' <<< ""
check "a second early, there's no password" 'said "Not yet" && ! said "$first" && state unlock_at=1172800'
lib 'RL_NOW=1100000; rl_main' <<< keep
check "the wait can be cancelled" 'state unlock_at=0'
lib 'RL_NOW=1172800; rl_main' <<< n
check "and then it doesn't count" '! said "$first"'
lib 'RL_NOW=2000000; rl_main' <<< y
lib 'RL_NOW=2172800; rl_main' < /dev/null
check "after the wait, the password shows" 'said "$first" && state revealed=1'
lib 'rl_main' < /dev/null
check "and it can be looked up again" 'said "$first"'
lib 'rl_prepare' <<< 5
check "locking again makes a new password and asks the price again" '[ "$(passwords)" = 2 ] && [ "$(last)" != "$first" ] && state price=5 && state revealed=0'

# --- Typing -------------------------------------------------------------------
second=$(last)
cat > "$T/type.py" <<'E'
import re, subprocess, sys
# Answers each word as it appears; the first try is wrong.
p = subprocess.Popen([sys.argv[1], "-c", "set -euo pipefail; . lockdown/removal-lock.sh; rl_main"],
                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
out, wrong = "", True
for line in p.stdout:
    out += line
    m = re.search(r"\d+ of \d+:  (\w+)", line)
    if m:
        p.stdin.write("wrong\n" if wrong else m.group(1).upper() + " \n")
        p.stdin.flush()
        wrong = False
print(out)
E
printf 'nope\n' > "$T/in"
lib 'rl_main' < "$T/in"
check "stopping halfway gives nothing" 'said "The lock stays" && ! said "$second" && state revealed=0'
python3 "$T/type.py" "$SH" > "$T/out"
check "typing the words gives the password" 'said "$second" && said "5 of 5" && state revealed=1'
check "a wrong word is asked again" 'said "Not quite" && [ "$(grep -c "^1 of 5" "$T/out")" = 2 ]'
check "it names the password before, in case that one is still on" 'said "the one before: $first"'
echo 'price=0' > "$RL_LIB/private/state"
lib 'RL_NOW=1000000; rl_main' <<< y
check "a damaged setting means the normal wait, not free" 'state unlock_at=1086400 && ! said "$second"'

# --- Installing ---------------------------------------------------------------
profile() { printf '%s\n' "$1" > "$T/new.mobileconfig"; }
fresh; lib 'rl_prepare' <<< 24h
echo "local.redditnsfwblocker OLD" > "$T/installed"
profile "local.redditnsfwblocker NEW"
lib 'rl_install "$FAKE/new.mobileconfig" NEW ""' < /dev/null; code=$?
check "the profile without a password is simply replaced" '[ $code = 0 ] && [ ! -f "$T/removed" ] && said "^Installed"'
check "the file with the password moves to the root-only folder" '[ ! -f "$T/new.mobileconfig" ] && [ -f "$RL_LIB/private/nsfw-blocker.mobileconfig" ]'
profile "local.redditnsfwblocker NEWER"
lib 'rl_install "$FAKE/new.mobileconfig" NEWER old-pass' < /dev/null
check "one with a password goes first" 'grep -q "identifier local.redditnsfwblocker -password old-pass" "$T/removed" && said "^Installed"'
touch "$T/refuse"; profile "local.redditnsfwblocker NEWEST"
lib 'rl_install "$FAKE/new.mobileconfig" NEWEST ""' < /dev/null
check "it doesn't claim the new one is on when it can't see it" 'said "couldn.t see that it.s the new one" && ! said "^Installed"'
rm -f "$T/installed"; profile "local.redditnsfwblocker NEWEST"
lib 'rl_install "$FAKE/new.mobileconfig" NEWEST ""' < /dev/null; code=$?
check "nothing installed is an error, said loudly" '[ $code != 0 ] && said "ISN.T INSTALLED"'
check "the file is put away then too" '[ ! -f "$T/new.mobileconfig" ]'

# --- The profile itself -------------------------------------------------------
cp -R lockdown extension "$T/"
printf 'nsfw-blocker\n\n' | DRY_RUN=1 "$SH" "$T/lockdown/lockdown.sh" > /dev/null
check "the profile asks for the removal password" 'python3 - "$T/lockdown/nsfw-blocker.mobileconfig" <<"PY"
import plistlib, sys
p = plistlib.load(open(sys.argv[1], "rb"))
assert p["PayloadRemovalDisallowed"] is True and p["HasRemovalPasscode"] is True
pw = [c for c in p["PayloadContent"] if c["PayloadType"] == "com.apple.profileRemovalPassword"]
assert len(pw) == 1 and pw[0]["RemovalPassword"] == "dry-run-only"
ids = [c["PayloadUUID"] for c in p["PayloadContent"]] + [p["PayloadUUID"]]
assert len(set(ids)) == len(ids)
PY'
check "the words are the same as Night Lock's" 'cmp -s lockdown/words.txt night-lock/share/words.txt'

echo; if [ "$fails" -eq 0 ]; then echo "All passed."; else echo "$fails failed."; exit 1; fi
