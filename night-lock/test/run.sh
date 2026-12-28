#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out
# Night Lock's tests. They run the background job one pass at a time in a
# scratch folder, with a fake clock, fake apps and fake cat windows, so they
# work on any Mac or Linux machine:  bash test/run.sh
set -u
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
export NIGHTLOCK_ROOT="$T/root" NIGHTLOCK_FAKE="$T/fake" NIGHTLOCK_WAIT=5 TZ=Europe/Lisbon
mkdir -p "$NIGHTLOCK_ROOT/Library/Application Support/Night Lock" "$NIGHTLOCK_FAKE" \
  "$T/home/Claude Projects/App Data/Night Lock" "$T/home/Claude Projects/App Data/Logs"
cp -R share "$NIGHTLOCK_ROOT/Library/Application Support/Night Lock/share"
PRIV="$NIGHTLOCK_ROOT/Library/Application Support/Night Lock/private"
mkdir -p "$PRIV"; printf 'user=me\nhome=%s\n' "$T/home" > "$PRIV/owner"
PUB="$NIGHTLOCK_ROOT/Users/Shared/Night Lock"
echo me > "$NIGHTLOCK_FAKE/user"; echo 5 > "$NIGHTLOCK_FAKE/idle"; : > "$NIGHTLOCK_FAKE/ps"

fails=0; n=0
ok() { n=$((n + 1)); printf 'ok   %s\n' "$1"; }
bad() { n=$((n + 1)); fails=$((fails + 1)); printf 'FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

at() { export NIGHTLOCK_NOW; NIGHTLOCK_NOW=$(date -d "$1" +%s); }
SH=${NIGHTLOCK_TEST_BASH:-bash}   # set to a bash 3.2 to test like macOS
pass() { "$SH" bin/nightlock-daemon --once; }
cli() { # runs the app's helper while the job takes one pass
  "$SH" bin/nightlock "$@" > "$T/cli.out" & local p=$!
  local i=0   # wait for the request itself, so a busy machine doesn't fail a check
  while [ "$i" -lt 100 ] && kill -0 "$p" 2>/dev/null && ! ls "$PUB/requests/"*.req > /dev/null 2>&1; do sleep 0.05; i=$((i + 1)); done
  pass; wait "$p"; cat "$T/cli.out"
}
dialogs() { cat "$NIGHTLOCK_FAKE/dialogs" 2>/dev/null; }
clear_fakes() { rm -f "$NIGHTLOCK_FAKE/dialogs" "$NIGHTLOCK_FAKE/kills" "$NIGHTLOCK_FAKE/answer"; }
status() { grep "^$1=" "$PUB/status" | cut -d= -f2-; }

# --- Turning on -----------------------------------------------------------
at "2026-12-14 20:00"; pass
check "starts off" '[ "$(status enabled)" = 0 ]'
check "status text says off" 'grep -q "Night Lock is off" "$PUB/summary.txt"'
out=$(cli on 21:30 06:30 3 "All browsers" Telegram WhatsApp Signal Claude ChatGPT)
check "too few words refused" 'grep -q "between 5 and 300" <<< "$out" && [ "$(status enabled)" = 0 ]'
out=$(cli on 06:30 21:30 10 Telegram)
check "a day instead of a night refused" 'grep -q "make a night" <<< "$out"'
out=$(cli on 21:30 06:30 12 "All browsers" Telegram WhatsApp Signal Claude ChatGPT)
check "turns on" 'grep -q "Night Lock is on" <<< "$out" && [ "$(status enabled)" = 1 ]'
check "history records it" 'grep -q "Turned on" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
out=$(cli on 22:00 06:30 5 Telegram)
check "can't change settings while on" 'grep -q "already on" <<< "$out" && [ "$(status start)" = 21:30 ]'
check "settings are root-only" '[ "$(stat -c %a "$PRIV/config")" = 600 ]'

# --- Warnings -------------------------------------------------------------
clear_fakes
at "2026-12-14 20:59"; pass
check "no cat an hour before" '[ -z "$(dialogs)" ]'
echo 500 > "$NIGHTLOCK_FAKE/idle"; at "2026-12-14 21:01"; pass
check "no cat while the Mac is idle" '[ -z "$(dialogs)" ]'
echo 5 > "$NIGHTLOCK_FAKE/idle"; at "2026-12-14 21:07"; pass
check "30-minute cat once you're back" 'dialogs | grep -q "In 30 minutes, at 21:30"'
check "it offers a postpone" 'dialogs | grep -q "Postpone 1 hour (2 left this week)"'
clear_fakes; at "2026-12-14 21:08"; pass
check "the 30-minute cat shows once" '[ -z "$(dialogs)" ]'
at "2026-12-14 21:26"; pass
check "5-minute cat" 'dialogs | grep -q "Five more minutes"'

# --- Lock time (no Little Snitch: the apps close) ---------------------------
cat > "$NIGHTLOCK_FAKE/ps" <<'PS'
  101 /Applications/Safari.app/Contents/MacOS/Safari
  102 /Applications/Telegram.app/Contents/MacOS/Telegram
  103 /System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
  104 /Applications/Claude.app/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)
  105 /Applications/Notes.app/Contents/MacOS/Notes
  106 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
PS
clear_fakes; at "2026-12-14 21:30"; pass
check "blocking at 21:30" '[ "$(status blocking)" = 1 ]'
check "nothing closes without a warning" '[ ! -s "$NIGHTLOCK_FAKE/kills" ]'
check "a save-your-work cat names the apps" 'dialogs | grep -q "Safari, Telegram, Claude, Google Chrome will close in 3 minutes"'
clear_fakes; at "2026-12-14 21:32:40"; pass
check "still open during the minute, and warned once" '[ ! -s "$NIGHTLOCK_FAKE/kills" ] && ! dialogs | grep -q "close in 3 minutes"'
check "goodnight cat once the warning is read" 'dialogs | grep -q "Lights out"'
clear_fakes; at "2026-12-14 21:33"; pass
check "closes them after the minute" 'grep -q "kill -TERM 101" "$NIGHTLOCK_FAKE/kills" && grep -q "kill -TERM 102" "$NIGHTLOCK_FAKE/kills" && grep -q "kill -TERM 104" "$NIGHTLOCK_FAKE/kills" && grep -q "kill -TERM 106" "$NIGHTLOCK_FAKE/kills"'
check "leaves other apps alone" '! grep -qE " (103|105)$" "$NIGHTLOCK_FAKE/kills"'
clear_fakes; at "2026-12-14 21:33:03"; pass
check "no force-quit before the grace time" '[ ! -s "$NIGHTLOCK_FAKE/kills" ]'
at "2026-12-14 21:33:06"; pass
check "force-quits what didn't close" 'grep -q "kill -KILL 101" "$NIGHTLOCK_FAKE/kills"'
printf '  201 /Applications/WhatsApp.app/Contents/MacOS/WhatsApp\n' > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-14 23:00"; pass
check "an app first opened later gets its own warning" 'dialogs | grep -q "WhatsApp will close in 3 minutes" && [ ! -s "$NIGHTLOCK_FAKE/kills" ]'
at "2026-12-14 23:03"; pass
check "and closes three minutes later" 'grep -q "kill -TERM 201" "$NIGHTLOCK_FAKE/kills"'
printf '  202 /Applications/WhatsApp.app/Contents/MacOS/WhatsApp\n' > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-14 23:04"; pass
check "reopened the same night, it closes at once" 'grep -q "kill -TERM 202" "$NIGHTLOCK_FAKE/kills"'
check "with a sleeping-cat note" 'dialogs | grep -q "WhatsApp is sleeping"'
printf '  203 /Applications/WhatsApp.app/Contents/MacOS/WhatsApp\n' > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-14 23:04:20"; pass
check "notes at most once a minute" 'grep -q "kill -TERM 203" "$NIGHTLOCK_FAKE/kills" && [ -z "$(dialogs)" ]'
out=$(cli postpone)
check "postpone during the lock gives an hour from now" 'grep -q "starts at 00:04" <<< "$out" && [ "$(status blocking)" = 0 ]'
: > "$NIGHTLOCK_FAKE/ps"
at "2026-12-15 06:29"; pass
check "still locked at 06:29" '[ "$(status blocking)" = 1 ]'
at "2026-12-15 06:30"; pass
check "free at 06:30" '[ "$(status blocking)" = 0 ]'

# --- Postpones: once a night, twice a week (weeks start on Monday) -------------
at "2026-12-15 20:00"; out=$(cli postpone)
check "too early to postpone" 'grep -q "from 21:00" <<< "$out"'
at "2026-12-15 21:10"; out=$(cli postpone)
check "second postpone of the week" 'grep -q "starts at 22:30" <<< "$out" && grep -q "left this week: 0" <<< "$out"'
out=$(cli postpone)
check "one postpone a night" 'grep -q "already postponed" <<< "$out"'
clear_fakes; at "2026-12-15 21:31"; pass
check "not locked after a postpone" '[ "$(status blocking)" = 0 ]'
at "2026-12-15 22:01"; pass
check "new 30-minute cat for the new time" 'dialogs | grep -q "at 22:30"'
check "no postpone button once used up" '! dialogs | grep -q "Postpone 1 hour"'
at "2026-12-15 22:30"; pass
check "locks at the new time" '[ "$(status blocking)" = 1 ]'
at "2026-12-16 21:10"; out=$(cli postpone)
check "no third postpone this week" 'grep -q "Both postpones" <<< "$out"'
at "2026-12-21 21:10"; out=$(cli postpone)
check "postpones come back on Monday" 'grep -q "Postponed" <<< "$out"'

# --- A postpone from the cat window ----------------------------------------------
at "2026-12-22 21:05"; clear_fakes
printf 'Postpone 1 hour (1 left this week)\t\n' > "$NIGHTLOCK_FAKE/answer"; pass; rm -f "$NIGHTLOCK_FAKE/answer"; pass
check "the window's postpone button works" '[ "$(status tonight_start)" = 22:30 ] && dialogs | grep -q "Postponed!"'

# --- Adding apps while on ------------------------------------------------------
out=$(cli add Discord Telegram)
check "can add an app while on" 'grep -q "Added: Discord" <<< "$out" && status apps | grep -q "|Discord"'
out=$(cli add "../evil")
check "odd app names refused" 'grep -q "Nothing new" <<< "$out"'

# --- Little Snitch: the apps stay open, offline -------------------------------
R=$NIGHTLOCK_ROOT
mkdir -p "$R/Applications/Safari.app" "$R/Applications/Telegram.app" "$R/Applications/Signal.app"
printf '%s\n' '{"version":1,"rules":[{"action":"allow","process":"/mine","remote":"any","notes":"my own rule"}]}' > "$NIGHTLOCK_FAKE/lsmodel.json"
cat > "$NIGHTLOCK_FAKE/littlesnitch" <<FAKELS
#!/bin/bash
M="$NIGHTLOCK_FAKE/lsmodel.json"
echo "\$*" >> "$NIGHTLOCK_FAKE/ls-calls"
[ -f "$NIGHTLOCK_FAKE/ls-noaccess" ] && { echo "Terminal access is off" >&2; exit 1; }
case \$1 in
  export-model) cp "\$M" "\$2" ;;
  restore-model) cp "\$2" "\$M" ;;
esac
FAKELS
chmod +x "$NIGHTLOCK_FAKE/littlesnitch"
model() { cat "$NIGHTLOCK_FAKE/lsmodel.json"; }
touch "$NIGHTLOCK_FAKE/ls-noaccess"
out=$("$SH" bin/nightlock-daemon --test-littlesnitch)
check "install test explains Terminal access" 'grep -q "Allow access via Terminal" <<< "$out"'
rm -f "$NIGHTLOCK_FAKE/ls-noaccess"
out=$("$SH" bin/nightlock-daemon --test-littlesnitch)
check "install test passes" 'grep -q "Little Snitch works" <<< "$out" && ! model | grep -q "install test"'
pass
check "status says the apps stay open offline" 'grep -q "stay open without internet" "$PUB/summary.txt"'
printf '  301 %s\n  302 %s\n' "$R/Applications/Safari.app/Contents/MacOS/Safari" "$R/Applications/Telegram.app/Contents/MacOS/Telegram" > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-23 21:30"; pass
check "night rules go into Little Snitch" '[ "$(model | grep -c "no internet at night")" = 3 ] && model | grep -q "my own rule"'
check "open apps aren't closed or warned while Little Snitch works" '[ ! -s "$NIGHTLOCK_FAKE/kills" ] && ! dialogs | grep -q "will close"'
check "goodnight says the apps are offline" 'dialogs | grep -q "offline now"'
clear_fakes; at "2026-12-23 21:35"; pass
check "still open minutes later" '[ ! -s "$NIGHTLOCK_FAKE/kills" ]'
printf '  311 %s\n  312 %s\n  313 /Users/me/Downloads/Signal.app/Contents/MacOS/Signal\n' "$R/Applications/Safari.app/Contents/MacOS/Safari" "$R/Applications/Telegram.app/Contents/MacOS/Telegram" > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-23 21:36"; pass
check "a copy Little Snitch didn't know gets its own rule, not closed" 'model | grep -q "Downloads/Signal.app" && [ ! -s "$NIGHTLOCK_FAKE/kills" ]'
node share/ls-rules.js remove "$NIGHTLOCK_FAKE/lsmodel.json" "$NIGHTLOCK_FAKE/lsmodel.json" > /dev/null
clear_fakes; at "2026-12-23 21:40"; pass
check "rules removed by hand: the apps close instead" 'dialogs | grep -q "Safari, Telegram, Signal will close in 3 minutes" && grep -q "rules were gone" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
at "2026-12-23 21:43"; pass
check "and do close" 'grep -q "kill -TERM 311" "$NIGHTLOCK_FAKE/kills"'
: > "$NIGHTLOCK_FAKE/ps"
node share/ls-rules.js add "$NIGHTLOCK_FAKE/lsmodel.json" "$NIGHTLOCK_FAKE/lsmodel.json" /x > /dev/null
at "2026-12-24 06:30"; pass
check "morning: night rules out, your own rules kept" '! model | grep -q "no internet at night" && model | grep -q "my own rule"'
touch "$NIGHTLOCK_FAKE/ls-noaccess"
printf '  321 %s\n' "$R/Applications/Telegram.app/Contents/MacOS/Telegram" > "$NIGHTLOCK_FAKE/ps"
clear_fakes; at "2026-12-24 21:30"; pass
check "Little Snitch refusing means closing, with the warning" 'dialogs | grep -q "Telegram will close in 3 minutes" && grep -q "couldn.t block" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
rm -f "$NIGHTLOCK_FAKE/ls-noaccess" "$NIGHTLOCK_FAKE/littlesnitch"; : > "$NIGHTLOCK_FAKE/ps"
at "2026-12-25 10:00"; pass

# --- Turning off ------------------------------------------------------------
clear_fakes; printf 'Keep the lock 🐱\t\n' > "$NIGHTLOCK_FAKE/answer"
out=$(cli unlock); pass
check "words window opens" 'grep -q "12 words" <<< "$out" && dialogs | grep -q "type these 12 words"'
check "keeping the lock keeps it" '[ "$(status enabled)" = 1 ]'
clear_fakes; printf 'Turn it off\tZzz  banana\nKeep the lock 🐱\t\n' > "$NIGHTLOCK_FAKE/answer"
cli unlock > /dev/null; pass
check "wrong words keep it on" '[ "$(status enabled)" = 1 ]'
check "wrong words ask again, with the typing kept" '[ "$(grep -c "type these 12 words" "$NIGHTLOCK_FAKE/dialogs")" = 2 ] && grep -q "prefill=Zzz  banana|" "$NIGHTLOCK_FAKE/dialogs"'
check "and say which word is wrong" 'dialogs | grep -q "Word 1 should be .*you typed \"zzz\""'
clear_fakes; echo @correct > "$NIGHTLOCK_FAKE/answer"
cli unlock > /dev/null; rm -f "$NIGHTLOCK_FAKE/answer"; pass
check "typing the words turns it off" '[ "$(status enabled)" = 0 ] && dialogs | grep -q "Night Lock is off"'
check "history records turning off" 'grep -q "Turned off" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
check "shown words carry invisible spaces, so pasting fails" 'grep "type these" "$NIGHTLOCK_FAKE/dialogs" > /dev/null && dialogs | grep -q "$(printf "\xe2\x80\x8b")"'

# --- Odd requests ------------------------------------------------------------
ln -s /etc/passwd "$PUB/requests/1-2-3.req"; pass
check "a linked request file is skipped" 'grep -q "Skipped a request" "$NIGHTLOCK_ROOT/Library/Logs/Night Lock.log"'
check "the run log shows up in App Data" '[ "$NIGHTLOCK_ROOT/Library/Logs/Night Lock.log" -ef "$T/home/Claude Projects/App Data/Logs/Night Lock.log" ]'
check "times are tidied" '[ "$(bash bin/nightlock check-time 9.5)" = "" ] && [ "$(bash bin/nightlock check-time 9:05)" = 09:05 ] && [ "$(bash bin/nightlock check-time 2130)" = 21:30 ]'

# --- Typing the words at night gives the apps their internet back at once -----
cat > "$NIGHTLOCK_FAKE/littlesnitch" <<FAKELS
#!/bin/bash
M="$NIGHTLOCK_FAKE/lsmodel.json"
case \$1 in
  export-model) cp "\$M" "\$2" ;;
  restore-model) cp "\$2" "\$M" ;;
esac
FAKELS
chmod +x "$NIGHTLOCK_FAKE/littlesnitch"
at "2027-01-04 20:00"; cli on 21:30 06:30 5 Telegram > /dev/null
printf '  401 %s\n' "$R/Applications/Telegram.app/Contents/MacOS/Telegram" > "$NIGHTLOCK_FAKE/ps"
at "2027-01-04 21:30"; pass
check "rules on for the night" 'model | grep -q "no internet at night"'
clear_fakes; echo @correct > "$NIGHTLOCK_FAKE/answer"
at "2027-01-04 21:30:20"; cli unlock > /dev/null; rm -f "$NIGHTLOCK_FAKE/answer"; pass
check "turning off takes the rules out right away" '[ "$(status enabled)" = 0 ] && ! model | grep -q "no internet at night" && model | grep -q "my own rule"'
check "and never closed the app" '[ ! -s "$NIGHTLOCK_FAKE/kills" ]'

# --- A postpone during the lock gives the internet back at once ---------------
at "2027-01-11 20:00"; cli on 21:30 06:30 5 Telegram > /dev/null
printf '  501 %s\n' "$R/Applications/Telegram.app/Contents/MacOS/Telegram" > "$NIGHTLOCK_FAKE/ps"
at "2027-01-11 21:30"; pass
at "2027-01-11 21:30:30"; pass
check "rules on at lock time" 'model | grep -q "no internet at night"'
at "2027-01-11 21:30:40"; out=$(cli postpone)
check "postpone takes the rules out right away" 'grep -q "starts at 22:30" <<< "$out" && ! model | grep -q "no internet at night"'
at "2027-01-11 22:30:40"; pass
check "and they come back at the new time" 'model | grep -q "no internet at night" && [ "$(status blocking)" = 1 ]'

# --- Turning off by waiting instead of typing ----------------------------------
at "2027-01-12 07:00"; echo @correct > "$NIGHTLOCK_FAKE/answer"; cli unlock > /dev/null
rm -f "$NIGHTLOCK_FAKE/answer"; pass; : > "$NIGHTLOCK_FAKE/ps"
at "2027-01-18 20:00"
for h in 0h 169h xh h; do
  out=$(cli on 21:30 06:30 "$h" Telegram)
  check "a wait of $h is refused" 'grep -q "between 1 and 168" <<< "$out" && [ "$(status enabled)" = 0 ]'
done
out=$(cli on 21:30 06:30 24h Telegram)
check "turns on with a wait" 'grep -q "take waiting 24 hours" <<< "$out" && [ "$(status enabled)" = 1 ] && [ "$(status method)" = wait ]'
check "the status says so" 'grep -q "Turning it off takes waiting 24 hours" "$PUB/summary.txt"'
out=$(cli keep)
check "nothing to cancel yet" 'grep -q "nothing changed" <<< "$out"'
clear_fakes; at "2027-01-18 22:00"; out=$(cli unlock)
check "asking starts the wait, without words" 'grep -q "turns off on Tuesday 19 January at 22:00" <<< "$out" && ! dialogs | grep -q "type these"'
check "the lock keeps working meanwhile" '[ "$(status enabled)" = 1 ] && [ "$(status blocking)" = 1 ] && model | grep -q "no internet at night"'
check "the status shows when it ends" '[ "$(status turning_off)" = yes ] && grep -q "Tuesday 19 January at 22:00" "$PUB/summary.txt"'
at "2027-01-19 10:00"; out=$(cli unlock)
check "asking again doesn't move the end" 'grep -q "Tuesday 19 January at 22:00" <<< "$out"'
out=$(cli keep)
check "the wait can be cancelled" 'grep -q "stays on" <<< "$out" && [ "$(status turning_off)" = no ]'
at "2027-01-19 22:00"; pass
check "a cancelled wait never ends" '[ "$(status enabled)" = 1 ] && [ "$(status blocking)" = 1 ]'
at "2027-01-19 22:30"; cli unlock > /dev/null
at "2027-01-20 22:29:59"; pass
check "still on a second before the end" '[ "$(status enabled)" = 1 ] && model | grep -q "no internet at night"'
clear_fakes; at "2027-01-20 22:30"; pass
check "off when the wait ends, with the internet back" '[ "$(status enabled)" = 0 ] && ! model | grep -q "no internet at night"'
check "a cat says why" 'grep -q "24 hours you waited are over" "$NIGHTLOCK_FAKE/dialogs"'
check "history records the wait" 'grep -q "Turned off, after waiting 24 hours" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
cli on 21:30 06:30 24h Telegram > /dev/null; pass
check "turning on again starts with no wait running" '[ "$(status enabled)" = 1 ] && [ "$(status turning_off)" = no ]'

# --- Settings from before the wait existed ---------------------------------------
sed -i.bak '/^method=/d; /^hours=/d' "$PRIV/config"; sed -i.bak '/^unlock_at=/d' "$PRIV/state"; pass
check "older settings keep working, with words" '[ "$(status enabled)" = 1 ] && [ "$(status method)" = words ]'

# --- Turning off by winning at Go -------------------------------------------------
at "2027-01-21 10:00"; echo @correct > "$NIGHTLOCK_FAKE/answer"; cli unlock > /dev/null
rm -f "$NIGHTLOCK_FAKE/answer"; pass
player() { printf '{"results":[{"id":%s,"username":"%s","ui_class":"%s"}]}' "$1" "$2" "$3" > "$NIGHTLOCK_FAKE/ogs-user.json"; }
# game STARTED(UTC) [key=json ...]: one finished game, me (77) as black beating a 15k bot, with changes
game() {
  node -e '
    var g = {id: 1, mode: "game", rengo: false, black: 77, white: 5, width: 13, height: 13, handicap: 0, komi: "7.50",
      outcome: "Resignation", black_lost: false, white_lost: true, annulled: false,
      started: process.argv[1], ended: process.argv[1].replace(/\.\d+Z/, "Z"),
      players: {black: {id: 77, username: "Me", ui_class: "", ranking: 12}, white: {id: 5, username: "TestBot", ui_class: "bot robot-1", ranking: 15.2}}};
    process.argv.slice(2).forEach(function (a) { var i = a.indexOf("="); g[a.slice(0, i)] = JSON.parse(a.slice(i + 1)); });
    console.log(JSON.stringify({results: [g]}));' "$@" > "$NIGHTLOCK_FAKE/ogs-games.json"
}
win() { node share/go-check.js win "$NIGHTLOCK_FAKE/ogs-games.json" 77 "$(date -d "2027-01-22T20:00:00Z" +%s)" 15 13; }
S=2027-01-22T21:00:00.123456Z
game $S; check "a win counts" '[ "$(win)" = "win	TestBot (15k, 13x13)" ]'
game $S 'outcome="12.5 points"' 'width=19' 'height=19'; check "by points, on a bigger board" 'win | grep -q "^win.*19x19"'
game $S black=5 white=77 black_lost=true white_lost=false 'players={"black":{"username":"B","ui_class":"bot","ranking":20}}'
check "a win as white" 'win | grep -q "^win.B (10k"'
game 2027-01-22T19:59:59Z; check "a game from before asking doesn't count" '[ "$(win)" = none ]'
game $S ended=null black_lost=true; check "a game still going doesn't count" '[ "$(win)" = none ]'
game $S black_lost=true white_lost=false; check "a loss doesn't count" 'win | grep -q "^no.TestBot won"'
game $S 'outcome="Timeout"'; check "a timeout doesn't count" 'win | grep -q "^no.*Timeout"'
game $S 'outcome="Cancellation"'; check "a cancelled game doesn't count" 'win | grep -q "^no.*Cancellation"'
game $S width=9 height=9; check "a small board doesn't count" 'win | grep -q "^no.*too small"'
game $S width=25; check "an odd board doesn't count" 'win | grep -q "^no"'
game $S handicap=4; check "handicap stones don't count" 'win | grep -q "^no.*handicap"'
game $S 'komi="0.50"'; check "a komi head start doesn't count" 'win | grep -q "^no.*head start"'
game $S 'players={"white":{"username":"Friend","ui_class":"supporter","ranking":25}}'; check "a win against a person doesn't count" 'win | grep -q "^no.*wasn.t against a bot"'
game $S 'players={"white":{"username":"Easy","ui_class":"bot","ranking":13.9}}'; check "a weak bot doesn't count" 'win | grep -q "^no.*weaker"'
game $S 'historical_ratings={"white":{"ranking":5}}'; check "the bot's rank at the time counts" 'win | grep -q "^no.*25k"'

player 77 Me ""
at "2027-01-22 12:00"
out=$(cli check-player "")
check "an empty player name is refused" 'grep -q "look like" <<< "$out"'
out=$(cli check-player me)
check "finds the player" 'grep -q "Found Me on" <<< "$out"'
out=$(cli check-player other)
check "an unknown player is refused" 'grep -q "no player called" <<< "$out"'
for o in go::11:me go:99k:13:me go:15k:11:me go:15k:13:other go:x:13:me; do
  out=$(cli on 21:30 06:30 "$o" Telegram); check "refuses $o" '[ "$(status enabled)" = 0 ]'
done
player 5 Me bot; out=$(cli on 21:30 06:30 go:15k:13:me Telegram)
check "a bot's name is refused" 'grep -q "is a bot" <<< "$out" && [ "$(status enabled)" = 0 ]'
player 77 Me ""; out=$(cli on 21:30 06:30 go:15k:13:me Telegram Safari)
check "turns on with Go" '[ "$(status enabled)" = 1 ] && [ "$(status method)" = go ] && grep -q "winning a game of Go on online-go.com as Me" "$PUB/summary.txt"'
check "the usual bot is amybot-beginner" '[ "$(bash bin/nightlock get go_bot)" = amybot-beginner ]'
game 2027-01-22T09:00:00Z; at "2027-01-22 21:30"; pass
check "at night the Go site is blocked too, until you ask" 'model | grep -q "no internet at night" && ! model | grep -q "online-go.com" && [ "$(status enabled)" = 1 ]'
at "2027-01-22 21:40"; out=$(cli unlock)
check "asking says what counts" 'grep -q "start a new game as Me against a bot ranked 15k or stronger, on a 13x13 board or bigger, without handicap" <<< "$out" && [ "$(status turning_off)" = yes ]'
check "and lets the browsers reach the Go site" '[ "$(node share/ls-rules.js count "$NIGHTLOCK_FAKE/lsmodel.json")" = 5 ] && [ "$(node share/ls-rules.js denies "$NIGHTLOCK_FAKE/lsmodel.json")" = 2 ]'
at "2027-01-22 21:41"; pass
check "an old win doesn't turn it off" '! grep -q "doesn.t count" "$PUB/summary.txt" && [ "$(status enabled)" = 1 ] && [ "$(status blocking)" = 1 ]'
game 2027-01-22T21:45:00Z handicap=2; at "2027-01-22 22:00"; pass
check "says why a game didn't count" '[ "$(status enabled)" = 1 ] && grep -q "had handicap stones against TestBot" "$PUB/summary.txt"'
cli keep > /dev/null
check "keeping the lock blocks the Go site again" '! model | grep -q "online-go.com" && [ "$(node share/ls-rules.js denies "$NIGHTLOCK_FAKE/lsmodel.json")" = 2 ]'
game 2027-01-22T22:01:00Z; at "2027-01-22 22:05"; pass
check "a win without asking does nothing" '[ "$(status enabled)" = 1 ]'
cli unlock > /dev/null; mv "$NIGHTLOCK_FAKE/ogs-games.json" "$T/games"; at "2027-01-22 22:10"; pass
check "online-go.com out of reach: the lock stays, and it says so" '[ "$(status enabled)" = 1 ] && grep -q "Couldn.t reach online-go.com" "$PUB/summary.txt"'
echo '<html>' > "$NIGHTLOCK_FAKE/ogs-games.json"; at "2027-01-22 22:11"; pass
check "a strange answer changes nothing" '[ "$(status enabled)" = 1 ]'
game 2027-01-22T22:12:00Z; clear_fakes; at "2027-01-22 22:30"; pass
check "winning opens the lock, with the internet back" '[ "$(status enabled)" = 1 ] && [ "$(status open)" = yes ] && [ "$(status blocking)" = 0 ] && ! model | grep -q "Night Lock" && model | grep -q "my own rule"'
check "a cat congratulates you" 'dialogs | grep -q "You beat TestBot (15k, 13x13) at Go"'
check "and says until when" 'grep -q "Night Lock is open until 01:30" "$NIGHTLOCK_FAKE/dialogs" && grep -q "open until Saturday 23 January at 01:30" "$PUB/summary.txt"'
check "with a button to turn it off for good" 'dialogs | grep -q "|Turn it off for good|"'
out=$(cli unlock); check "asking again while open changes nothing" 'grep -q "already open" <<< "$out" && [ "$(status turning_off)" = no ]'
clear_fakes; at "2027-01-23 00:55"; pass; check "still open 3 hours minus a bit, no cat yet" '[ "$(status open)" = yes ] && [ -z "$(dialogs)" ]'
at "2027-01-23 01:01"; pass; check "a cat 30 minutes before it closes again" 'dialogs | grep -q "at 01:30"'
clear_fakes; at "2027-01-23 01:26"; pass; check "and 5 minutes before" 'dialogs | grep -q "At 01:30 the apps go offline"'
at "2027-01-23 01:30"; pass
check "after 3 hours it closes again by itself" '[ "$(status open)" = no ] && [ "$(status blocking)" = 1 ] && model | grep -q "no internet at night"'
out=$(cli off); check "the button for good doesn't work while it's closed" 'grep -q "Win a game" <<< "$out" && [ "$(status enabled)" = 1 ]'
out=$(cli on 21:30 06:30 5 Telegram); check "and its settings are fixed again" 'grep -q "already on" <<< "$out"'
game 2027-01-23T04:45:00Z; at "2027-01-23 04:40"; cli unlock > /dev/null; clear_fakes; at "2027-01-23 05:00"; pass; clear_fakes
at "2027-01-23 06:10"; pass; check "a win late in the night: open until morning, no false warning" '[ "$(status blocking)" = 0 ] && [ -z "$(dialogs)" ]'
at "2027-01-23 21:30"; pass; check "locked again the next night" '[ "$(status blocking)" = 1 ]'
at "2027-01-23 21:40"; cli unlock > /dev/null; game 2027-01-23T21:45:00Z; at "2027-01-23 21:50"; pass
out=$(cli keep); check "you can close it again sooner" 'grep -q "closed again" <<< "$out" && [ "$(status open)" = no ] && [ "$(status blocking)" = 1 ]'
cli unlock > /dev/null; game 2027-01-23T21:55:00Z; at "2027-01-23 22:00"; pass
out=$(cli on 21:30 06:30 go::9:me Telegram)
check "while open, the settings can be changed, and it stays open" '[ "$(status go_size)" = 9 ] && [ "$(status open)" = yes ] && grep -q "stays open until" <<< "$out"'
check "without a rank, the bot to beat is amybot-beginner" 'grep -q "against amybot-beginner, or any bot at least as strong (25k), on a 9x9 board or bigger" <<< "$out"'
cli keep > /dev/null
game 2027-01-24T00:15:00Z width=9 height=9 'players={"white":{"id":605979,"username":"amybot-beginner","ui_class":"bot","ranking":5}}'
at "2027-01-24 00:10"; cli unlock > /dev/null; at "2027-01-24 01:00"; pass
check "beating it opens the lock" '[ "$(status open)" = yes ] && grep -q "Beat amybot-beginner (25k, 9x9)" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'
cli on 21:30 06:30 go::13:me Telegram > /dev/null
at "2027-01-24 10:00"; cli unlock > /dev/null; rm -f "$NIGHTLOCK_FAKE/ogs-games.json"; clear_fakes
at "2027-01-24 22:00"; pass
check "after 12 hours without a win the lock stays on" '[ "$(status enabled)" = 1 ] && [ "$(status turning_off)" = no ] && dialogs | grep -q "12 hours to win"'

# --- Turning off by winning at Go in Just Go ----------------------------------------
echo @correct > "$NIGHTLOCK_FAKE/answer"; rm -f "$NIGHTLOCK_FAKE/ogs-user.json"
JG="$T/home/Library/Application Support/com.Studio-Amateur.JustGo/RecentGames"
# saved WHEN BLACK WHITE RESULT(1 black, 2 white) SIZE [HANDICAP] [MODE]: a game as Just Go writes it, passes and all
saved() {
  local t; t=$(date -d "$1" +%s)
  printf '{\n    "$id": 0,\n    "$type": "0|GameRecord, Assembly-CSharp",\n    "BlackName": "%s",\n    "WhiteName": "%s",\n    "BoardSize": %s,\n    "GameEnvironment": 1,\n    "GameMode": %s,\n    "GameResult": %s,\n    "ResultDetails": "x",\n    "Moves": {\n        "$id": 1,\n        "$rlength": 2,\n        "$rcontent": [\n            {\n                "$id": 2,\n                "x": -2,\n                "y": -2\n            },\n            $iref:2\n        ]\n    },\n    "Handicap": {\n        "$id": 3,\n        "$rlength": %s,\n        "$rcontent": [\n        ]\n    },\n    "WhiteWinRates": {\n        "$rcontent": [\n            NaN,\n            0.5\n        ]\n    }\n}' \
    "$2" "$3" "$5" "${7-0}" "$4" "${6-0}" > "$JG/match_$t.sav"
}
at "2027-01-25 10:00"; cli keep > /dev/null; load_off() { sed -i "s/^enabled=.*/enabled=0/" "$PRIV/state"; pass; }; load_off
out=$(cli just-go-levels); check "Just Go not installed: says so" 'grep -q "Couldn.t find Just Go" <<< "$out"'
mkdir -p "$JG"
out=$(cli just-go-levels); check "no games yet: says what to do" 'grep -q "two different levels" <<< "$out"'
saved "2027-01-20 10:00" Zed Novice 2 9
out=$(cli just-go-levels); check "one game doesn't tell which name is yours" 'grep -q "two different levels" <<< "$out"'
saved "2027-01-20 11:00" Amateur Zed 1 9; saved "2027-01-20 12:00" Zed "Pro One" 1 9 0 2
out=$(cli just-go-levels); check "lists the levels you've played, not career players" '[ "$out" = "Levels: Amateur|Novice" ]'
for o in justgo:13:Legend justgo:11:Novice justgo:13: "justgo:13:Amateur|Novice" justgo:13:Zed; do
  out=$(cli on 21:30 06:30 "$o" Telegram); check "refuses $o" '[ "$(status enabled)" = 0 ]'
done
out=$(cli on 21:30 06:30 justgo:13:Novice Telegram Safari)
check "turns on with Just Go" '[ "$(status enabled)" = 1 ] && [ "$(status go_where)" = justgo ] && grep -q "in Just Go as Zed (against the computer at level Novice or stronger, on a 13x13 board or bigger, without handicap)" <<< "$out"'
saved "2027-01-25 21:00" Zed Novice 1 13; at "2027-01-25 21:40"; pass; out=$(cli unlock)
check "asking says what counts" 'grep -q "Open Just Go and start a new game against the computer at level Novice" <<< "$out"'
at "2027-01-25 21:41"; pass
check "a win from before asking doesn't count" '[ "$(status enabled)" = 1 ] && [ "$(status turning_off)" = yes ]'
check "online-go.com stays blocked" '! model | grep -q "online-go.com" && model | grep -q "no internet at night"'
m=42
nope() { # NAME WHY saved-arguments: a game that must not turn the lock off
  local name=$1 why=$2; shift 2
  saved "2027-01-25 21:$m" "$@"; m=$((m + 1)); at "2027-01-25 21:$m"; pass
  check "Just Go: $name" '[ "$(status enabled)" = 1 ] && grep -q "$why" "$PUB/summary.txt"'
}
nope "a loss doesn't count" "Novice won that one" Zed Novice 2 13
nope "a loss as white doesn't count" "Novice won that one" Novice Zed 1 13
nope "a small board doesn't count" "9x9 board, which is too small" Zed Novice 1 9
nope "handicap stones don't count" "handicap stones" Zed Novice 1 13 2
nope "a weaker level doesn't count" "not Zed against Novice" Zed Beginner 1 13
nope "a level it doesn't know doesn't count" "not Zed against Novice" Zed Mystery 1 13
nope "under another name doesn't count" "not Zed against Novice" Novice Beginner 2 13
echo '{"half' > "$JG/match_$(date -d "2027-01-25 21:50" +%s).sav"; at "2027-01-25 21:51"; pass
check "a broken file changes nothing" '[ "$(status enabled)" = 1 ]'
saved "2027-01-25 21:52" Novice Zed 2 13; clear_fakes; at "2027-01-25 21:53"; pass
check "winning in Just Go opens the lock, with the internet back" '[ "$(status open)" = yes ] && ! model | grep -q "Night Lock" && dialogs | grep -q "You beat Novice (Just Go, 13x13) at Go"'

check "Just Go starts from Amateur" '[ "$(NIGHTLOCK_ROOT=/nowhere bash bin/nightlock get jg_level)$(NIGHTLOCK_ROOT=/nowhere bash bin/nightlock get jg_size)" = Amateur9 ]'
cli on 21:30 06:30 justgo:9:Novice Telegram > /dev/null; cli keep > /dev/null; at "2027-01-25 22:00"; cli unlock > /dev/null
saved "2027-01-25 22:05" Zed Amateur 1 9; at "2027-01-25 22:06"; pass
check "a stronger level counts too, and 9x9 when chosen" '[ "$(status open)" = yes ] && grep -q "Beat Amateur (Just Go, 9x9)" "$T/home/Claude Projects/App Data/Night Lock/history.txt"'

clear_fakes; out=$(cli off)
check "while open, one click turns it off for good" '[ "$(status enabled)" = 0 ] && [ "$(status open)" = no ] && dialogs | grep -q "Night Lock is off"'
cli on 21:30 06:30 justgo:9:Novice Telegram > /dev/null; at "2027-01-25 22:10"; cli unlock > /dev/null
saved "2027-01-25 22:15" Zed Amateur 1 9; printf 'Turn it off for good\t\nOkay\t\n' > "$NIGHTLOCK_FAKE/answer"; at "2027-01-25 22:16"; pass; pass
check "so does the button on the winning cat" '[ "$(status enabled)" = 0 ]'
at "2027-01-26 22:00"; pass; check "and it doesn't come back" '[ "$(status enabled)" = 0 ] && [ "$(status blocking)" = 0 ]'
# the levels themselves, straight from the reader: fine to be quick
levels=$(bash -c '. bin/nightlock-lib.sh; echo "Amateur|${NL_JUSTGO_LEVELS#*Amateur|}"')
for l in Qualified Experienced Proficient Semi-Pro Expert Master "Top Player" professional "Grand Master" Legend Novice Amateur; do
  rm -f "$JG"/*; saved "2027-01-26 10:00" Zed "$l" 1 9
  r=$(node share/go-check.js justgo-win Zed "$levels" 9 "$JG"/*)
  if [ "$l" = Novice ]; then check "from Amateur up, $l doesn't count" '[ "${r%%	*}" = no ]'
  else check "from Amateur up, $l counts" '[ "${r%%	*}" = win ]'; fi
done

rm -rf "$T"
printf '\n%s of %s checks passed.\n' $((n - fails)) "$n"
[ "$fails" -eq 0 ]
