#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out and others
# Tests of share/go-check.js, which decides whether a game counts as a win.
#   bash test/go-reader.sh
# shellcheck source=test/helpers.sh
. "$(dirname "$0")/helpers.sh"
E="2027-01-22T21:10:00Z"; ENDED=$(date -d "$E" +%s)
answer() { # what the reader says about games that ended from 20:00 on, against at least a 15k on 13x13
  node share/go-check.js win "$NIGHTLOCK_FAKE/ogs-games.json" 77 "$(date -d "2027-01-22T20:00:00Z" +%s)" 43200 15 13
}

# --- online-go.com ------------------------------------------------------------
game $E; check "a win counts, with the time it ended" '[ "$(answer)" = "win	$ENDED	TestBot (15k, 13x13)" ]'
game $E 'outcome="12.5 points"' 'width=19' 'height=19'; check "by points, on a bigger board" 'answer | grep -q "^win.*19x19"'
game $E black=5 white=77 black_lost=true white_lost=false 'players={"black":{"username":"B","ui_class":"bot","ranking":20}}'
check "a win as white" 'answer | grep -q "^win.*B (10k"'
game 2027-01-22T19:59:59Z; check "a game that ended too early doesn't count" '[ "$(answer)" = none ]'
game $E 'started="2027-01-22T19:30:00.123456Z"'; check "a game may have started before that" 'answer | grep -q "^win"'
game $E 'started="2027-01-22T09:09:59.123456Z"'; check "but not take more than 12 hours" 'answer | grep -q "^no.*took more than 12 hours"'
game $E ended=null black_lost=true; check "a game still going doesn't count" '[ "$(answer)" = none ]'
game $E "${LOST[@]}"; check "a loss doesn't count" 'answer | grep -q "^no.TestBot won"'
game $E; more_games 2027-01-22T21:40:00Z "${LOST[@]}"; check "a loss after a win doesn't take the win away" 'answer | grep -q "^win	$ENDED"'
game 2027-01-22T20:30:00Z; more_games $E width=19 height=19; check "of two wins, the last one counts" 'answer | grep -q "^win	$ENDED.*19x19"'
game $E 'outcome="Timeout"'; check "a timeout doesn't count" 'answer | grep -q "^no.*Timeout"'
game $E 'outcome="Cancellation"'; check "a cancelled game doesn't count" 'answer | grep -q "^no.*Cancellation"'
game $E width=9 height=9; check "a small board doesn't count" 'answer | grep -q "^no.*too small"'
game $E width=25; check "an odd board doesn't count" 'answer | grep -q "^no"'
game $E handicap=4; check "handicap stones don't count" 'answer | grep -q "^no.*handicap"'
game $E 'komi="0.50"'; check "a komi head start doesn't count" 'answer | grep -q "^no.*head start"'
game $E 'players={"white":{"username":"Friend","ui_class":"supporter","ranking":25}}'; check "a win against a person doesn't count" 'answer | grep -q "^no.*wasn.t against a bot"'
game $E 'players={"white":{"username":"Easy","ui_class":"bot","ranking":13.9}}'; check "a weak bot doesn't count" 'answer | grep -q "^no.*weaker"'
game $E 'historical_ratings={"white":{"ranking":5}}'; check "the bot's rank at the time counts" 'answer | grep -q "^no.*25k"'

# --- Just Go --------------------------------------------------------------------
mkdir -p "$JG"
ALL=$(bash -c '. bin/nightlock-lib.sh; echo "$NL_JUSTGO_LEVELS"')
FROM_AMATEUR="Amateur|${ALL#*Amateur|}"
levels() { node share/go-check.js justgo-levels "$ALL" "$JG"/*; }
jg() { node share/go-check.js justgo-win Zed "$ALL" "$FROM_AMATEUR" 9 "$JG"/*; }
saved "2027-01-20 10:00" Zed Novice 2 9
check "one game tells which name is yours" '[ "$(levels)" = "Zed	Novice" ]'
saved "2027-01-20 11:00" Amateur Zed 1 9; saved "2027-01-20 12:00" Zed "Pro One <size=9>(9p)</size>" 1 9 0 2
check "lists the levels you've played, not career players" '[ "$(levels)" = "Zed	Amateur|Novice" ]'
no_saves; saved "2027-01-20 10:00" Zed Niveau 2 9; saved "2027-01-20 11:00" Zed Autre 2 9
check "levels under names it doesn't know: you're the one in most games" '[ "$(levels)" = "Zed	Autre|Niveau" ]'
no_saves; saved "2027-01-20 10:00" Zed Novice 2 9; saved "2027-01-20 11:00" "New Name" Novice 2 9
check "after renaming yourself, you're still not the level in most games" '[ "$(levels)" = "New Name	Novice" ]'
no_saves; saved "2027-01-20 10:00" Zed Niveau 2 9
check "one game against such a level can't tell" '! levels 2> /dev/null'

for l in Beginner Novice Amateur Qualified Experienced Proficient Semi-Pro Expert Master "Top Player" professional "Grand Master" Legend; do
  no_saves; saved "2027-01-26 10:00" Zed "$l" 1 9; r=$(jg)
  case $l in
    Beginner|Novice) check "from Amateur up, $l doesn't count" '[ "${r%%	*}" = no ]' ;;
    *) check "from Amateur up, $l counts" '[ "$r" = "win	$(date -d "2027-01-26 10:00" +%s)	$l (Just Go, 9x9)" ]' ;;
  esac
done
no_saves; saved "2027-01-26 10:00" "New Name" Amateur 1 9
check "a win still counts after renaming yourself in Just Go" 'jg | grep -q "^win"'
no_saves; saved "2027-01-26 10:00" Amateur Novice 1 9
check "naming yourself after a level doesn't help" 'jg | grep -q "^no"'
no_saves; saved "2027-01-26 10:00" Zed Amateur 1 9; saved "2027-01-26 10:30" Zed Amateur 2 9
check "a loss after a win doesn't take the win away here either" 'jg | grep -q "^win"'
no_saves; saved "2027-01-26 10:00" "Zed <size=9>(18k)</size>" "Pro One <size=9>(10k)</size>" 1 9 0 2
check "a career game doesn't count, and it says so" 'jg | grep -q "^no.*Zed (18k) against Pro One (10k) wasn.t a plain game against the computer"'

finish
