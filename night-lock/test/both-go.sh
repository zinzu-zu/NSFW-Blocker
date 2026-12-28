#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out and others
# Tests that one lock opens with a win on either online-go.com or Just Go.  bash test/both-go.sh
# shellcheck source=test/helpers.sh
. "$(dirname "$0")/helpers.sh"
little_snitch; running 11 Safari 12 Telegram; player 77 Me ""; no_games
is_locked() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = no ] && [ "$(status blocking)" = 1 ] && ! reaches Safari example.com; }
is_open() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = yes ] && [ "$(status blocking)" = 0 ] && only_own_rules; }

at "2027-01-22 12:00"; pass; out=$(cli on 21:30 06:30 go::9:Amateur:me Telegram Safari)
check "turning it on names both, also before Just Go is there" 'grep -q "on online-go.com as Me (against amybot-beginner, or any bot ranked 25k or stronger) or in Just Go (against the computer at level Amateur or stronger), on a 9x9 board or bigger, without handicap" <<< "$out"'
at "2027-01-22 21:30"; pass
check "locked, online-go.com open, no complaint about a missing Just Go" 'is_locked && reaches Safari online-go.com && ! grep -q "Couldn.t" "$PUB/summary.txt"'
mkdir -p "$JG"; saved "2027-01-22 21:40" Zed Amateur 1 9; at "2027-01-22 21:41"; pass
check "a win in Just Go opens it" 'is_open && dialogs | grep -q "You beat Amateur (Just Go, 9x9)"'
at "2027-01-23 00:40"; pass; check "3 hours later it closes again" is_locked
more_games "2027-01-23 00:50" width=9 height=9; at "2027-01-23 00:51"; pass
check "the same lock opens with a win on online-go.com" 'is_open && dialogs | grep -q "You beat TestBot"'
at "2027-01-23 03:50"; pass; check "and closes again" is_locked

more_games "2027-01-23 04:00" "${LOST[@]}"; saved "2027-01-23 04:01" Zed Novice 1 9; at "2027-01-23 04:02"; pass
check "it says for each one why the last game doesn't count" 'is_locked && grep -q "On online-go.com, your last game doesn.t count: TestBot won" "$PUB/summary.txt" && grep -q "In Just Go, your last game doesn.t count: it was Zed against Novice" "$PUB/summary.txt"'
mv "$NIGHTLOCK_FAKE/ogs-games.json" "$T/"; saved "2027-01-23 04:10" Zed Legend 1 9; at "2027-01-23 04:11"; pass
check "with online-go.com out of reach, Just Go still opens it" is_open
no_games; cli keep > /dev/null; at "2027-01-23 04:20"; pass
touch "$NIGHTLOCK_FAKE/keeps-out"; at "2027-01-23 04:29"; pass
check "macOS keeping it out of Just Go: says so" 'is_locked && grep -q "Couldn.t read Just Go.s saved games since" "$PUB/summary.txt"'
more_games "2027-01-23 04:30" width=9 height=9; at "2027-01-23 04:31"; pass; check "and online-go.com still opens it" is_open
mv "$NIGHTLOCK_FAKE/keeps-out" "$T/"; cli keep > /dev/null

at "2027-01-23 21:30"; pass; echo 5000 > "$NIGHTLOCK_FAKE/idle"; at "2027-01-23 21:30:40"; pass
a=$(grep -c games "$NIGHTLOCK_FAKE/ogs-calls"); saved "2027-01-23 21:31" Zed Amateur 1 9; at "2027-01-23 21:31:20"; pass
check "away from the Mac: Just Go is looked at every 30 seconds, online-go.com isn't" 'is_open && [ "$(grep -c games "$NIGHTLOCK_FAKE/ogs-calls")" = "$a" ]'
echo 5 > "$NIGHTLOCK_FAKE/idle"
more_games "2027-01-23 22:00" width=9 height=9; saved "2027-01-23 22:05" Zed Amateur 1 9; at "2027-01-23 22:06"; pass
check "wins on both at once: open until 3 hours after the last one" 'is_open && grep -q "until Sunday 24 January at 01:05" "$PUB/summary.txt"'

finish
