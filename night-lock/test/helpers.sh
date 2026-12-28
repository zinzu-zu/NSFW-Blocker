# shellcheck shell=bash
# shellcheck disable=SC2034,SC2016  # used by the test files that read this one; $id and so on are Just Go's
# What Night Lock's test files share. They run the background job one pass at a
# time in a scratch folder, with a fake clock, fake apps, fake cat windows and a
# fake Little Snitch, so they work on any Mac or Linux machine.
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
HISTORY="$T/home/Claude Projects/App Data/Night Lock/history.txt"
LOG="$NIGHTLOCK_ROOT/Library/Logs/Night Lock.log"
echo me > "$NIGHTLOCK_FAKE/user"; echo 5 > "$NIGHTLOCK_FAKE/idle"; : > "$NIGHTLOCK_FAKE/ps"

fails=0; n=0
ok() { n=$((n + 1)); printf 'ok   %s\n' "$1"; }
bad() { n=$((n + 1)); fails=$((fails + 1)); printf 'FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
finish() { rm -rf "$T"; printf '%s of %s checks passed.\n' $((n - fails)) "$n"; [ "$fails" -eq 0 ]; }

at() { export NIGHTLOCK_NOW; NIGHTLOCK_NOW=$(date -d "$1" +%s); }
SH=${NIGHTLOCK_TEST_BASH:-bash}   # set to a bash 3.2 to test like macOS
pass() { "$SH" bin/nightlock-daemon --once; }
start_up() { "$SH" bin/nightlock-daemon --first; }   # one pass, as right after starting
cli() { # runs the app's helper while the job takes one pass
  "$SH" bin/nightlock "$@" > "$T/cli.out" & local p=$!
  local i=0   # wait for the request itself, so a busy machine doesn't fail a check
  while [ "$i" -lt 100 ] && kill -0 "$p" 2>/dev/null && ! ls "$PUB/requests/"*.req > /dev/null 2>&1; do sleep 0.05; i=$((i + 1)); done
  pass; wait "$p"; cat "$T/cli.out"
}
dialogs() { cat "$NIGHTLOCK_FAKE/dialogs" 2>/dev/null; }
clear_fakes() { rm -f "$NIGHTLOCK_FAKE/dialogs" "$NIGHTLOCK_FAKE/kills" "$NIGHTLOCK_FAKE/answer"; }
status() { grep "^$1=" "$PUB/status" | cut -d= -f2-; }
app() { printf '%s/Applications/%s.app/Contents/MacOS/%s' "$NIGHTLOCK_ROOT" "$1" "$1"; }
running() { # PID APP ...: these apps run now
  : > "$NIGHTLOCK_FAKE/ps"
  while [ $# -gt 0 ]; do printf '  %s %s\n' "$1" "$(app "$2")" >> "$NIGHTLOCK_FAKE/ps"; shift 2; done
}

# A Little Snitch with one rule of the owner's own. While the file ls-FLAW is in
# the fake folder it has that flaw:
#   ls-noaccess     its Terminal tool refuses
#   ls-refuses-sites   it refuses rules files that name a site
#   ls-loses-sites     it takes them, but forgets the site, so the rule allows everything
#   ls-filter-off   its rules do nothing
little_snitch() {
  mkdir -p "$NIGHTLOCK_ROOT/Applications/Safari.app" "$NIGHTLOCK_ROOT/Applications/Telegram.app" "$NIGHTLOCK_ROOT/Applications/Signal.app"
  printf '%s\n' '{"version":1,"rules":[{"action":"allow","process":"/mine","remote":"any","notes":"my own rule"}]}' > "$NIGHTLOCK_FAKE/lsmodel.json"
  cat > "$NIGHTLOCK_FAKE/littlesnitch" <<FAKELS
#!/bin/bash
cd "$NIGHTLOCK_FAKE" || exit 1
echo "\$1" >> ls-calls
[ -f ls-noaccess ] && { echo "Terminal access is off" >&2; exit 1; }
case \$1 in
  export-model) cp lsmodel.json "\$2" ;;
  restore-model)
    if [ -f ls-refuses-sites ] && grep -q remote-domains "\$2"; then echo "invalid rule" >&2; exit 1; fi
    if [ -f ls-loses-sites ]; then sed 's/"remote-domains": "[^"]*"/"remote": "any"/' "\$2" > lsmodel.json; else cp "\$2" lsmodel.json; fi ;;
esac
FAKELS
  # What curl can open meanwhile. While the file "offline" is there: nothing.
  cat > "$NIGHTLOCK_FAKE/can-open" <<CANOPEN
#!/bin/bash
[ -f "$NIGHTLOCK_FAKE/offline" ] && exit 1
[ -f "$NIGHTLOCK_FAKE/ls-filter-off" ] && exit 0
site=\${1#https://}
node "$PWD/test/fake-firewall.js" "$NIGHTLOCK_FAKE/lsmodel.json" /usr/bin/curl "\${site%%/*}"
CANOPEN
  chmod +x "$NIGHTLOCK_FAKE/littlesnitch" "$NIGHTLOCK_FAKE/can-open"
}
model() { cat "$NIGHTLOCK_FAKE/lsmodel.json"; }
night_rules() { model | grep -q "no internet at night"; }
only_own_rules() { ! model | grep -q "Night Lock" && model | grep -q "my own rule"; }
reaches() { node test/fake-firewall.js "$NIGHTLOCK_FAKE/lsmodel.json" "$(app "$1")" "$2"; }   # APP SITE

# ---- online-go.com -----------------------------------------------------------
player() { printf '{"results":[{"id":%s,"username":"%s","ui_class":"%s"}]}' "$1" "$2" "$3" > "$NIGHTLOCK_FAKE/ogs-user.json"; }
no_games() { echo '{"results":[]}' > "$NIGHTLOCK_FAKE/ogs-games.json"; }
# more_games ENDED [key=json ...]: one more finished game, me (77) as black beating a
# 15k bot on 13x13 in ten minutes, with changes. ENDED is a time as "date" reads it.
more_games() {
  node -e '
    var fs = require("fs"), file = process.argv[1], ended = Number(process.argv[2]), all = {results: []};
    function iso(s) { return new Date(s * 1000).toISOString().replace("Z", "456Z"); }
    try { all = JSON.parse(fs.readFileSync(file, "utf8")); } catch (e) {}
    var g = {id: all.results.length + 1, mode: "game", rengo: false, black: 77, white: 5, width: 13, height: 13, handicap: 0, komi: "7.50",
      outcome: "Resignation", black_lost: false, white_lost: true, annulled: false, started: iso(ended - 600), ended: iso(ended),
      players: {black: {id: 77, username: "Me", ui_class: "", ranking: 12}, white: {id: 5, username: "TestBot", ui_class: "bot robot-1", ranking: 15.2}}};
    process.argv.slice(3).forEach(function (a) { var i = a.indexOf("="); g[a.slice(0, i)] = JSON.parse(a.slice(i + 1)); });
    all.results.unshift(g);
    fs.writeFileSync(file, JSON.stringify(all));' "$NIGHTLOCK_FAKE/ogs-games.json" "$(date -d "$1" +%s)" "${@:2}"
}
game() { no_games; more_games "$@"; }
LOST=(black_lost=true white_lost=false)   # changes that make it a loss

# ---- Just Go -------------------------------------------------------------------
JG="$T/home/Library/Application Support/com.Studio-Amateur.JustGo/RecentGames"
no_saves() { rm -f "${JG:?}"/match_*.sav; }
# saved ENDED BLACK WHITE RESULT(1 black, 2 white) SIZE [HANDICAP] [MODE]: a game as Just Go writes it, passes and all
saved() {
  local t; t=$(date -d "$1" +%s)
  printf '{\n    "$id": 0,\n    "$type": "0|GameRecord, Assembly-CSharp",\n    "BlackName": "%s",\n    "WhiteName": "%s",\n    "BoardSize": %s,\n    "GameEnvironment": 1,\n    "GameMode": %s,\n    "GameResult": %s,\n    "ResultDetails": "x",\n    "Moves": {\n        "$id": 1,\n        "$rlength": 2,\n        "$rcontent": [\n            {\n                "$id": 2,\n                "x": -2,\n                "y": -2\n            },\n            $iref:2\n        ]\n    },\n    "Handicap": {\n        "$id": 3,\n        "$rlength": %s,\n        "$rcontent": [\n        ]\n    },\n    "WhiteWinRates": {\n        "$rcontent": [\n            NaN,\n            0.5\n        ]\n    }\n}' \
    "$2" "$3" "$5" "${7-0}" "$4" "${6-0}" > "$JG/match_$t.sav"
}
