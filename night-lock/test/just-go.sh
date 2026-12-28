#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out and others
# Tests of opening the lock by winning in Just Go, and of the lock coming back when
# there is no Little Snitch.  bash test/just-go.sh
# shellcheck source=test/helpers.sh
. "$(dirname "$0")/helpers.sh"
little_snitch; running 11 Safari 12 Telegram
is_locked() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = no ] && [ "$(status blocking)" = 1 ] && ! reaches Safari example.com; }
is_open() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = yes ] && [ "$(status blocking)" = 0 ] && only_own_rules; }

# --- Turning on --------------------------------------------------------------------
at "2027-01-25 10:00"; pass
check "Just Go not installed: says so" 'cli just-go-levels | grep -q "Couldn.t find Just Go"'
mkdir -p "$JG"
check "no games yet: says what to do" 'cli just-go-levels | grep -q "Finish a game against the computer"'
cli on 21:30 06:30 go::9:Amateur: Telegram > /dev/null
check "no player name and no games: refused, because nothing could open the lock" '[ "$(status enabled)" = 0 ]'
touch "$NIGHTLOCK_FAKE/keeps-out"
check "macOS keeping Night Lock out: says so" 'cli just-go-levels | grep -q "doesn.t let Night Lock read"'
mv "$NIGHTLOCK_FAKE/keeps-out" "$T/"
saved "2027-01-20 10:00" Zed Novice 2 9
check "one game is enough" '[ "$(cli just-go-levels)" = "Levels: Novice" ]'
saved "2027-01-20 11:00" Amateur Zed 1 9
for o in go::13:Novice: go::11:Amateur: "go::13:Amateur|Legend:" go::13:Zed: justgo:13:Amateur; do
  cli on 21:30 06:30 "$o" Telegram > /dev/null; check "refuses $o" '[ "$(status enabled)" = 0 ]'
done
check "it suggests Amateur on 9x9" '[ "$(NIGHTLOCK_ROOT=/nowhere bash bin/nightlock get jg_level)$(NIGHTLOCK_ROOT=/nowhere bash bin/nightlock get go_size)" = Amateur9 ]'
check "and offers the levels from Amateur up to Legend" '[ "$(bash bin/nightlock just-go-choices | sed -n "1p;\$p" | tr "\n" ,)" = Amateur,Legend, ] && [ "$(bash bin/nightlock just-go-choices | wc -l)" -eq 11 ]'
saved "2027-01-25 09:59" Zed Amateur 1 13
out=$(cli on 21:30 06:30 go::13:Amateur: Telegram Safari)
check "turns on with only Just Go, without a player name" '[ "$(status enabled)" = 1 ] && grep -q "winning a game of Go in Just Go (against the computer at level Amateur or stronger), on a 13x13 board or bigger, without handicap" <<< "$out" && ! grep -q online-go <<< "$out"'
at "2027-01-25 10:01"; pass
check "a win from before turning it on doesn't count" '[ "$(status open)" = no ]'

# --- Games that don't count -----------------------------------------------------------
at "2027-01-25 21:30"; pass; check "locked at 21:30" is_locked
check "online-go.com stays blocked: Just Go doesn't need it" '! reaches Safari online-go.com'
m=31
nope() { # NAME WHY saved-arguments: a game that must not open the lock
  local name=$1 why=$2; shift 2
  saved "2027-01-25 21:$m" "$@"; m=$((m + 1)); at "2027-01-25 21:$m"; pass
  check "$name" 'is_locked && grep -q "$why" "$PUB/summary.txt"'
}
nope "a loss doesn't count" "Amateur won that one" Zed Amateur 2 13
nope "a loss as white doesn't count" "Amateur won that one" Amateur Zed 1 13
nope "a small board doesn't count" "9x9 board, which is too small" Zed Amateur 1 9
nope "handicap stones don't count" "handicap stones" Zed Amateur 1 13 2
nope "a weaker level doesn't count" "not you against Amateur" Zed Novice 1 13
nope "a level it doesn't know doesn't count" "not you against Amateur" Zed Mystery 1 13
nope "beating a weaker level under a level's name doesn't count" "not you against Amateur" Amateur Beginner 1 13
echo '{"half' > "$JG/match_$(date -d "2027-01-25 21:$m" +%s).sav"; at "2027-01-25 21:$((m + 1))"; pass
check "a broken file changes nothing" is_locked
saved "2027-01-25 23:50" Zed Amateur 1 13; at "2027-01-25 21:50"; pass
check "nor does a game that hasn't happened yet" is_locked

# --- Winning, without asking for anything first ------------------------------------------
clear_fakes; saved "2027-01-25 22:00" Amateur Zed 2 13; at "2027-01-25 22:00:10"; pass; at "2027-01-25 22:00:40"; pass
check "a win in Just Go opens the lock, with the internet back" 'is_open && dialogs | grep -q "You beat Amateur (Just Go, 13x13) at Go" && grep -q "open until 01:00" "$NIGHTLOCK_FAKE/dialogs"'
no_saves; at "2027-01-26 00:59"; pass; check "still open a minute before the end, whatever happens to the file" is_open
at "2027-01-26 01:00"; pass; check "3 hours after the win it closes again by itself" is_locked
saved "2027-01-26 01:10" "New Name" Legend 1 19; at "2027-01-26 01:11"; pass
check "a stronger level and a bigger board count, also after renaming yourself" is_open
cli keep > /dev/null; at "2027-01-26 01:12"; pass; check "closed by hand, that win doesn't open it again" is_locked
at "2027-01-26 20:00"; pass; saved "2027-01-26 20:30" Zed Amateur 1 13; at "2027-01-26 20:31"; pass
at "2027-01-26 21:30"; pass; check "a win before the lock moves tonight's start" is_open
at "2027-01-26 23:30"; pass; check "to 3 hours after the win" is_locked
echo 5000 > "$NIGHTLOCK_FAKE/idle"; saved "2027-01-26 23:40" Zed Amateur 1 13; at "2027-01-26 23:41"; pass
check "it looks for wins even if the Mac seems idle" is_open
echo 5 > "$NIGHTLOCK_FAKE/idle"; clear_fakes; out=$(cli off)
check "while open, one click turns it off for good" '[ "$(status enabled)" = 0 ] && [ "$(status open)" = no ] && dialogs | grep -q "Night Lock is off"'

# --- Without Little Snitch: the apps close, and get their warning again after a win ------------
mv "$NIGHTLOCK_FAKE/littlesnitch" "$T/"; clear_fakes
at "2027-01-27 12:00"; cli on 21:30 06:30 go::9:Amateur: Telegram Safari > /dev/null
at "2027-01-27 21:30"; pass; at "2027-01-27 21:33"; pass
check "without Little Snitch the apps close" 'grep -q "kill -TERM 11" "$NIGHTLOCK_FAKE/kills" && grep -q "kill -TERM 12" "$NIGHTLOCK_FAKE/kills"'
running; saved "2027-01-27 21:50" Zed Amateur 1 9; at "2027-01-27 21:51"; pass
check "a win opens the lock" '[ "$(status open)" = yes ]'
clear_fakes; running 21 Safari; at "2027-01-28 00:49"; pass
check "and the apps run again" '[ ! -s "$NIGHTLOCK_FAKE/kills" ]'
clear_fakes; at "2027-01-28 00:50"; pass
check "closing again, they get 3 minutes to save your work first" 'dialogs | grep -q "Safari will close in 3 minutes" && [ ! -s "$NIGHTLOCK_FAKE/kills" ]'
at "2027-01-28 00:53"; pass; check "and then close" 'grep -q "kill -TERM 21" "$NIGHTLOCK_FAKE/kills"'

finish
