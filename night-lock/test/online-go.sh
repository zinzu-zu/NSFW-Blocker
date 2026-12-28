#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out and others
# Tests of opening the lock by winning on online-go.com.  bash test/online-go.sh
# shellcheck source=test/helpers.sh
. "$(dirname "$0")/helpers.sh"
little_snitch; running 11 Safari 12 Telegram; player 77 Me ""; no_games
is_locked() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = no ] && [ "$(status blocking)" = 1 ] && ! reaches Safari example.com; }
is_open() { [ "$(status enabled)" = 1 ] && [ "$(status open)" = yes ] && [ "$(status blocking)" = 0 ] && only_own_rules; }

# --- Turning on --------------------------------------------------------------------
at "2027-01-22 12:00"; pass
check "an empty player name is refused" 'cli check-player "" | grep -q "look like"'
check "finds the player" 'cli check-player me | grep -q "Found Me on"'
check "an unknown player is refused" 'cli check-player other | grep -q "no player called"'
for o in go::11:Amateur:me go:99k:13:Amateur:me go:15k:11:Amateur:me go:15k:13:Amateur:other go:x:13:Amateur:me; do
  cli on 21:30 06:30 "$o" Telegram > /dev/null; check "refuses $o" '[ "$(status enabled)" = 0 ]'
done
player 5 Me bot; out=$(cli on 21:30 06:30 go:15k:13:Amateur:me Telegram)
check "a bot's name is refused" 'grep -q "is a bot" <<< "$out" && [ "$(status enabled)" = 0 ]'
player 77 Me ""; game "2027-01-22 11:59"; cli on 21:30 06:30 go:15k:13:Amateur:me Telegram Safari > /dev/null
check "turns on with Go" '[ "$(status enabled)" = 1 ] && [ "$(status method)" = go ] && grep -q "winning a game of Go on online-go.com as Me" "$PUB/summary.txt"'
check "the usual bot is amybot-beginner" '[ "$(bash bin/nightlock get go_bot)" = amybot-beginner ]'
at "2027-01-22 12:01"; pass
check "a win from before turning it on doesn't count" '[ "$(status open)" = no ] && [ -z "$(dialogs)" ]'

# --- Winning during the lock, without asking for anything first --------------------------
at "2027-01-22 21:30"; pass
check "locked at 21:30" is_locked
check "but the browser reaches online-go.com" 'reaches Safari online-go.com && reaches Safari cdn.online-go.com'
more_games "2027-01-22 21:50" "${LOST[@]}"; at "2027-01-22 21:51"; pass
check "a loss keeps the lock, and it says so" 'is_locked && grep -q "On online-go.com, your last game doesn.t count: TestBot won that one" "$PUB/summary.txt"'
clear_fakes; more_games "2027-01-22 22:20"; at "2027-01-22 22:20:40"; pass
check "a win opens the lock, with the internet back" is_open
check "a cat congratulates you, and says until when" 'dialogs | grep -q "You beat TestBot (15k, 13x13) at Go" && grep -q "Night Lock is open until 01:20" "$NIGHTLOCK_FAKE/dialogs"'
check "with a button to turn it off for good" 'dialogs | grep -q "|Turn it off for good|"'
check "the app says so too" 'grep -q "open until Saturday 23 January at 01:20" "$PUB/summary.txt"'
clear_fakes; at "2027-01-22 22:22"; pass
check "it congratulates once" 'is_open && [ -z "$(dialogs)" ]'
at "2027-01-23 00:45"; pass; check "still open later, no cat yet" 'is_open && [ -z "$(dialogs)" ]'
at "2027-01-23 00:51"; pass; check "a cat 30 minutes before it closes again" 'dialogs | grep -q "at 01:20"'
clear_fakes; at "2027-01-23 01:16"; pass; check "and 5 minutes before" 'dialogs | grep -q "At 01:20 the apps go offline"'
at "2027-01-23 01:20"; pass
check "3 hours after the win it closes again by itself" is_locked
check "online-go.com stays reachable for another game" 'reaches Safari online-go.com'
at "2027-01-23 01:21"; pass; check "the same win doesn't count twice" is_locked
check "the button for good doesn't work while it's closed" 'cli off | grep -q "Win a game" && is_locked'
check "nor does changing the settings" 'cli on 21:30 06:30 5 Telegram | grep -q "already on" && is_locked'
more_games "2027-01-23 01:40"; at "2027-01-23 01:41"; pass; check "another win opens it again" is_open
more_games "2027-01-23 02:40"; clear_fakes; at "2027-01-23 02:41"; pass
check "and one while it's open starts the 3 hours over" 'is_open && grep -q "open until 05:40" "$NIGHTLOCK_FAKE/dialogs"'
at "2027-01-23 05:40"; pass; check "then closed again" is_locked
more_games "2027-01-23 05:45"; at "2027-01-23 05:46"; pass; clear_fakes; at "2027-01-23 06:20"; pass
check "a win late at night: open until the morning, no false warning" 'is_open && [ -z "$(dialogs)" ]'
at "2027-01-23 21:30"; pass; check "locked again the next night" is_locked

# --- Winning before the lock ---------------------------------------------------------
more_games "2027-01-24 13:55"; at "2027-01-24 14:00"; pass
check "a win in the afternoon opens it then" '[ "$(status open)" = yes ]'
at "2027-01-24 21:30"; pass; check "but doesn't change the night" is_locked
at "2027-01-25 20:14"; pass; more_games "2027-01-25 20:15"; at "2027-01-25 20:15:30"; pass
clear_fakes; at "2027-01-25 21:05"; pass; check "after a win at 20:15, no cat at 21:05" '[ -z "$(dialogs)" ]'
at "2027-01-25 21:30"; pass; check "and no lock at 21:30" is_open
at "2027-01-25 23:15"; pass; check "but at 23:15" is_locked

# --- Closing it again, and turning it off for good -------------------------------------
more_games "2027-01-25 23:20"; at "2027-01-25 23:21"; pass; at "2027-01-25 23:25"; out=$(cli keep)
check "you can close it again sooner" 'grep -q "closed again" <<< "$out" && is_locked'
at "2027-01-25 23:26"; pass; check "and that win doesn't open it again" is_locked
out=$(cli keep); check "nothing to keep when it's closed" 'grep -q "nothing changed" <<< "$out" && is_locked'
out=$(cli unlock)
check "the app says what to do, and changes nothing" 'grep -q "Win a game of Go on online-go.com as Me (against a bot ranked 15k or stronger) or in Just Go (against the computer at level Amateur or stronger), on a 13x13 board or bigger, without handicap" <<< "$out" && is_locked'
more_games "2027-01-25 23:30" handicap=2; at "2027-01-25 23:31"; pass; out=$(cli unlock)
check "and why your last game didn't count" 'grep -q "handicap stones against TestBot" <<< "$out" && is_locked'
more_games "2027-01-25 23:40"; at "2027-01-25 23:41"; pass
check "asking while it's open says until when" 'cli unlock | grep -q "already open, until Tuesday 26 January at 02:40"'
out=$(cli on 21:30 06:30 go::9:Amateur:me Telegram Safari)
check "while open, the settings can be changed, and it stays open" '[ "$(status go_size)" = 9 ] && is_open && grep -q "stays open until" <<< "$out"'
check "without a rank, the bot to beat is amybot-beginner" 'grep -q "against amybot-beginner, or any bot ranked 25k or stronger)" <<< "$out"'
at "2027-01-26 02:40"; pass; check "closed again after the change too" is_locked
more_games "2027-01-26 02:50" width=9 height=9 'players={"white":{"id":605979,"username":"amybot-beginner","ui_class":"bot","ranking":5}}'
clear_fakes; printf 'Turn it off for good\t\nOkay\t\n' > "$NIGHTLOCK_FAKE/answer"; at "2027-01-26 02:51"; pass; pass
check "beating amybot-beginner on 9x9 counts then" 'grep -q "Beat amybot-beginner (25k, 9x9)" "$HISTORY"'
check "the button on the winning cat turns it off for good" '[ "$(status enabled)" = 0 ] && only_own_rules && dialogs | grep -q "Night Lock is off"'
at "2027-01-26 22:00"; pass; check "and it doesn't come back" '[ "$(status enabled)" = 0 ] && [ "$(status blocking)" = 0 ] && only_own_rules'

# --- online-go.com out of reach ------------------------------------------------------------
clear_fakes; at "2027-01-27 12:00"; cli on 21:30 06:30 go::9:Amateur:me Telegram Safari > /dev/null
mv "$NIGHTLOCK_FAKE/ogs-games.json" "$T/games-aside"
for m in 30 31 32 33; do at "2027-01-27 21:$m"; pass; done
check "the lock stays, and it says since when" 'is_locked && grep -q "Couldn.t reach online-go.com since 21:30" "$PUB/summary.txt"'
check "the log says it once" '[ "$(grep -c "Couldn.t reach online-go.com since" "$LOG")" = 1 ]'
echo '<html>' > "$NIGHTLOCK_FAKE/ogs-games.json"; at "2027-01-27 21:40"; pass
check "a strange answer changes nothing" is_locked
game "2027-01-27 21:35" width=9 height=9; at "2027-01-27 21:41"; pass
check "back again, it finds the win from meanwhile" 'is_open && ! grep -q "Couldn.t reach" "$PUB/summary.txt"'
cli off > /dev/null

# --- How often it asks -----------------------------------------------------------------------
no_games; at "2027-01-28 12:00"; cli on 21:30 06:30 go::9:Amateur:me Telegram Safari > /dev/null; pass
asked() { grep -c games "$NIGHTLOCK_FAKE/ogs-calls"; }
a=$(asked); at "2027-01-28 12:00:20"; pass; check "not more than every 30 seconds" '[ "$(asked)" = "$a" ]'
at "2027-01-28 12:00:30"; pass; check "then again" '[ "$(asked)" = $((a + 1)) ]'
echo 500 > "$NIGHTLOCK_FAKE/idle"; at "2027-01-28 12:02"; pass; check "rarely while you're away from the Mac" '[ "$(asked)" = $((a + 1)) ]'
at "2027-01-28 12:05:30"; pass; check "but it still does" '[ "$(asked)" = $((a + 2)) ]'
at "2027-01-28 12:06:30"; pass; echo 5 > "$NIGHTLOCK_FAKE/idle"; pass; check "and at once when you're back" '[ "$(asked)" = $((a + 3)) ]'
at "2027-01-28 11:00"; pass; check "a clock set back doesn't stop it" '[ "$(asked)" = $((a + 4)) ]'
at "2027-01-28 11:00:05"; start_up; check "after a restart it looks at once, and the log says what it found" '[ "$(asked)" = $((a + 5)) ] && grep -q "Go: first look on online-go.com: none" "$LOG"'

# --- Little Snitch and the way to online-go.com ------------------------------------------------
touch "$NIGHTLOCK_FAKE/ls-refuses-sites"; at "2027-01-28 21:30"; pass
check "Little Snitch refusing the way through: locked, without closing the apps" 'is_locked && ! reaches Safari online-go.com && [ ! -s "$NIGHTLOCK_FAKE/kills" ] && ! dialogs | grep -q "will close"'
mv "$NIGHTLOCK_FAKE/ls-refuses-sites" "$T/"; at "2027-01-29 06:30"; pass; check "the morning takes those rules out" only_own_rules
touch "$NIGHTLOCK_FAKE/ls-loses-sites"; at "2027-01-29 21:30"; pass
check "the log shows the rule it kept" 'grep -q "Little Snitch kept .*allow.*any" "$LOG"'
check "Little Snitch forgetting the site: nothing is let through" 'is_locked && [ "$(model | grep -c "Night Lock")" = "$(node share/ls-rules.js denies "$NIGHTLOCK_FAKE/lsmodel.json")" ]'
check "the app tells you to play elsewhere then" 'cli unlock | grep -q "blocks online-go.com too"'
mv "$NIGHTLOCK_FAKE/ls-loses-sites" "$T/"; at "2027-01-30 06:30"; pass; at "2027-01-30 21:30"; pass
check "the next night it tries again" 'is_locked && reaches Safari online-go.com && cli unlock | grep -q "your browsers can open online-go.com and nothing else"'
game "2027-01-30 21:40" width=9 height=9; at "2027-01-30 21:41"; pass; check "and a win still opens it" is_open
cli off > /dev/null; at "2027-01-31 12:00"

# --- Updating from the versions where you had to ask first, and to pick one of the two ------------
no_games; cli on 21:30 06:30 go::9:Amateur:me Telegram Safari > /dev/null
sed -i.bak '/^go_from=/d' "$PRIV/state"; printf 'go_since=0\nls_go=0\n' >> "$PRIV/state"
sed -i.bak '/^jg_/d' "$PRIV/config"; printf 'go_where=ogs\njg_level=\njg_me=\n' >> "$PRIV/config"
game "2027-01-31 21:35" width=9 height=9; at "2027-01-31 21:36"; pass
check "after the update a win counts without asking" is_open
cli keep > /dev/null; mkdir -p "$JG"; saved "2027-01-31 21:50" Amateur Zed 2 9; at "2027-01-31 21:51"; pass
check "and so does one in Just Go, though online-go.com was picked" 'is_open && dialogs | grep -q "You beat Amateur (Just Go, 9x9)"'

finish
