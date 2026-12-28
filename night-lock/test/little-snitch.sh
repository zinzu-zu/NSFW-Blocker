#!/bin/bash
# shellcheck disable=SC2016,SC2034  # the checks are strings run by eval, reading $out and others
# Tests of the way through Little Snitch to online-go.com, and of restarts and updates
# in the middle of a night.  bash test/little-snitch.sh
# shellcheck source=test/helpers.sh
. "$(dirname "$0")/helpers.sh"
little_snitch; running 11 Safari 12 Telegram; player 77 Me ""; no_games

# --- The installer's test --------------------------------------------------------------
install_test() { "$SH" bin/nightlock-daemon --test-littlesnitch; }
at "2027-02-01 12:00"; pass
check "no word about Go when the lock doesn't need it" 'install_test | grep -q "Little Snitch works" && ! install_test | grep -q "Go"'
cli on 21:30 06:30 go::9:Amateur:me Telegram Safari > /dev/null; out=$(install_test)
check "with Go, it tries the way through for real" 'grep -q "online-go.com and nothing else" <<< "$out"'
check "and leaves nothing behind" only_own_rules
touch "$NIGHTLOCK_FAKE/ls-loses-sites"; out=$(install_test)
check "says when Little Snitch blocks the Go site too" 'grep -q "blocks online-go.com too" <<< "$out" && only_own_rules'
check "and so does the app" 'cli unlock | grep -q "blocks online-go.com too"'
mv "$NIGHTLOCK_FAKE/ls-loses-sites" "$T/"; install_test > /dev/null
check "until the next install finds it works" 'cli unlock | grep -q "your browsers can open online-go.com and nothing else"'
touch "$NIGHTLOCK_FAKE/offline"; out=$(install_test); mv "$NIGHTLOCK_FAKE/offline" "$T/"
check "offline, it can't tell, and that's fine" 'grep -q "Little Snitch works" <<< "$out" && ! grep -q "blocks online-go.com" <<< "$out" && only_own_rules'
touch "$NIGHTLOCK_FAKE/ls-filter-off"; out=$(install_test); mv "$NIGHTLOCK_FAKE/ls-filter-off" "$T/"
check "says when Little Snitch blocks nothing at all" 'grep -q "didn.t block" <<< "$out" && only_own_rules'

# --- Restarts --------------------------------------------------------------------------------
stopped_halfway() { sed -i.bak 's/^ls_on=.*/ls_on=0/' "$PRIV/state"; }   # rules in place, but not noted down
at "2027-02-01 21:30"; pass; stopped_halfway; at "2027-02-02 09:00"; start_up
check "night rules left over from before a restart go away in the daytime" only_own_rules
at "2027-02-02 21:30"; pass; stopped_halfway; at "2027-02-02 21:31"; start_up
check "at night they're taken in charge" 'night_rules && ! reaches Safari example.com && reaches Safari online-go.com && ! dialogs | grep -q "will close"'
at "2027-02-03 06:30"; pass; check "and go away in the morning" only_own_rules
calls=$(wc -l < "$NIGHTLOCK_FAKE/ls-calls"); at "2027-02-03 12:00"; start_up
check "a start without leftovers changes nothing in Little Snitch" 'only_own_rules && ! tail -n +$((calls + 1)) "$NIGHTLOCK_FAKE/ls-calls" | grep -q restore'

node share/ls-rules.js test-add "$NIGHTLOCK_FAKE/lsmodel.json" "$NIGHTLOCK_FAKE/lsmodel.json" /usr/bin/curl > /dev/null; start_up
check "what's left of an interrupted install test goes away too" only_own_rules

at "2027-02-03 22:00"; pass; at "2027-02-03 13:00"; pass
check "the Mac's clock set back during the lock: the apps don't stay offline by day" only_own_rules

# --- Updating Night Lock during the lock -----------------------------------------------------------
at "2027-02-03 21:30"; pass
sed -i.bak '/^ls_site=/d; /^go_from=/d' "$PRIV/state"
node share/ls-rules.js add "$NIGHTLOCK_FAKE/lsmodel.json" "$NIGHTLOCK_FAKE/lsmodel.json" "$(app Safari)" "$(app Telegram)" > /dev/null
check "the older version blocked online-go.com until you asked" '! reaches Safari online-go.com'
at "2027-02-03 21:35"; start_up
check "after the update the browser reaches it" 'reaches Safari online-go.com && ! reaches Safari example.com && ! reaches Telegram example.com'
at "2027-02-04 21:30"; pass; sed -i.bak '/^ls_site=/d' "$PRIV/state"; touch "$NIGHTLOCK_FAKE/ls-noaccess"; clear_fakes; at "2027-02-04 21:30:30"; pass
mv "$NIGHTLOCK_FAKE/ls-noaccess" "$T/"; at "2027-02-04 21:35"; pass
check "if Little Snitch refuses that change, the night rules stay and no app closes" 'night_rules && ! reaches Safari example.com && ! dialogs | grep -q "will close"'
game "2027-02-04 21:40" width=9 height=9; at "2027-02-04 21:41"; pass
check "and a win opens the lock" '[ "$(status open)" = yes ] && only_own_rules'

finish
