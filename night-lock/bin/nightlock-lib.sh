# Night Lock: settings and the pieces the background job and the app share.
# shellcheck disable=SC2034  # settings used by the scripts that source this file
# Sourced by nightlock-daemon (runs as root) and nightlock (runs as you).
# Written for the bash 3.2 that comes with macOS: no associative arrays, no ${x,,}.

# ---- Settings (the one place for them) -------------------------------------
NL_DEFAULT_START=21:30          # when the lock starts each night
NL_DEFAULT_END=06:30            # when it ends in the morning
NL_DEFAULT_WORDS=30             # words to type to turn the lock off
NL_DEFAULT_APPS="All browsers|Telegram|WhatsApp|Signal|Claude|ChatGPT"
NL_MIN_WORDS=5
NL_MAX_WORDS=300
NL_DEFAULT_METHOD=words         # how the lock turns off: words (type them), wait (hours) or go (win a game)
NL_DEFAULT_HOURS=24             # hours to wait, when turning off works by waiting
NL_MIN_HOURS=1
NL_MAX_HOURS=168                # a week
NL_GO_BOT="amybot-beginner"     # the bot to beat when turning off takes winning at Go (owner's choice)
NL_GO_BOT_PAGE="https://online-go.com/player/605979/"
NL_DEFAULT_GO_RANK=25k          # that bot's rank. Bots at least this strong count too, in case it's away
NL_DEFAULT_GO_SIZE=9            # the smallest board that counts, on online-go.com and in Just Go: 9, 13 or 19
NL_GO_OPEN_HOURS=3              # a win opens the lock until this long after the game; then it closes again
NL_GO_LONGEST_HOURS=12          # a game on online-go.com that took longer doesn't count, so an almost-won one can't be kept for later
NL_GO_CHECK_SECONDS=30          # how often Night Lock looks for a win
NL_GO_AWAY_SECONDS=300          # how often online-go.com is asked while nobody uses the Mac
NL_GO_TIMEOUT=8                 # longest one question to online-go.com may take
NL_GO_SITE=online-go.com
NL_OTHER_SITE=www.apple.com     # the install test checks that the night rules block this one
NL_JUSTGO_GAMES="Library/Application Support/com.Studio-Amateur.JustGo/RecentGames"   # in your home folder
NL_DEFAULT_JUSTGO_LEVEL=Amateur # the weakest level that counts, unless you pick a stronger one (owner's choice)
# Just Go's levels, weakest first: from Amateur (10k) up to Legend (9p), as the owner
# read them in the game. Levels after the chosen one count too; a level missing here
# never counts. Capitals, spaces and hyphens don't matter.
NL_JUSTGO_LEVELS="Beginner|Novice|Amateur|Qualified|Experienced|Proficient|Semi-pro|Expert|Master|Top player|Professional|Grand master|Legend"
NL_JUSTGO_PAGE="steam://rungameid/1862520"   # starts Just Go
NL_JUSTGO_MAX_BYTES=2000000     # a bigger "saved game" isn't one
NL_JUSTGO_LOOK_BACK=60          # how many of the newest saved games are read to list the levels
NL_POSTPONES_PER_WEEK=2         # weeks start on Monday
NL_POSTPONE_MINUTES=60
NL_WARN_FIRST=30                # minutes before the lock: first cat
NL_WARN_LAST=5                  # minutes before the lock: second cat
NL_ACTIVE_SECONDS=120           # "in use" = keyboard or mouse touched this recently
NL_LOOP_SECONDS=3               # how often the background job looks
NL_KILL_GRACE=5                 # seconds between asking an app to quit and forcing it
NL_NOTE_GAP=60                  # at most one "app is sleeping" cat a minute
NL_DIALOG_WAIT=600              # a cat window closes by itself after 10 minutes
NL_LOG_MAX=1000000              # rotate the run log past 1 MB
NL_CLOSE_WARNING=180            # seconds to save your work before an app closes (3 minutes)
NL_USE_LITTLESNITCH=1           # 1: cut the apps' internet with Little Snitch when it works
NL_LS_CHECK_SECONDS=60          # how often the night rules are checked
NL_LS_WAIT=90                   # longest a Little Snitch command may take
NL_LITTLESNITCH="/Applications/Little Snitch.app/Contents/Components/littlesnitch:/usr/local/bin/littlesnitch"
NL_APP_DIRS="/Applications:/Applications/Utilities:/System/Applications:/System/Volumes/Preboot/Cryptexes/App/System/Applications"

# Every path can sit under NIGHTLOCK_ROOT, so the tests run in a scratch folder.
NL_ROOT=${NIGHTLOCK_ROOT:-}
NL_HOME="$NL_ROOT/Library/Application Support/Night Lock"
NL_BIN="$NL_HOME/bin"
NL_SHARE="$NL_HOME/share"
NL_PRIV="$NL_HOME/private"      # root only: settings, state, unlock answers
NL_PUB="$NL_ROOT/Users/Shared/Night Lock"   # anyone reads: status
NL_REQ="$NL_PUB/requests"       # anyone drops a request here; root reads it
NL_LOG="$NL_ROOT/Library/Logs/Night Lock.log"
NL_ZWSP=$'\xe2\x80\x8b'         # zero-width space, so pasted words never match

# ---- Small helpers ----------------------------------------------------------
nl_now() { printf '%s\n' "${NIGHTLOCK_NOW:-$(date +%s)}"; }

# nl_fmt EPOCH FORMAT: local time, on macOS (date -r) and Linux (date -d @).
nl_fmt() { date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2"; }

# Patterns live in variables: bash 3.2 and 5 read them the same way then.
NL_RE_TIME='^([01][0-9]|2[0-3]):[0-5][0-9]$'
NL_RE_LOOSE_TIME='^([0-9]{1,2}):?([0-9]{2})$'
NL_RE_APP="^[A-Za-z0-9 ._+&()'-]{1,60}\$"
NL_RE_NUMBER='^[0-9]{1,4}$'
NL_RE_RANK='^([0-9]{1,2})([kd])$'

nl_valid_time() { [[ $1 =~ $NL_RE_TIME ]]; }

# nl_norm_time "9:5" -> "09:05"; fails on anything that isn't a time.
nl_norm_time() {
  local t=${1//[[:space:]]/} h m
  t=${t//./:}
  [[ $t =~ $NL_RE_LOOSE_TIME ]] || return 1
  h=$((10#${BASH_REMATCH[1]})); m=$((10#${BASH_REMATCH[2]}))
  [ "$h" -le 23 ] && [ "$m" -le 59 ] || return 1
  printf '%02d:%02d\n' "$h" "$m"
}

nl_minutes() { echo $(( 10#${1%%:*} * 60 + 10#${1##*:} )); }

# Minutes after noon, so a night (start in the evening, end in the morning) is
# one straight stretch: 21:30 -> 570, 06:30 -> 1110.
nl_rel() { echo $(( ( $(nl_minutes "$1") - 720 + 1440 ) % 1440 )); }

# A night must start before it ends, counted from noon to noon.
nl_valid_night() { nl_valid_time "$1" && nl_valid_time "$2" && [ "$(nl_rel "$1")" -lt "$(nl_rel "$2")" ]; }

nl_valid_app() { [[ $1 =~ $NL_RE_APP ]] && [[ $1 != *..* ]] && [[ $1 != .* ]]; }

nl_valid_hours() { [[ $1 =~ $NL_RE_NUMBER ]] && [ "$((10#$1))" -ge "$NL_MIN_HOURS" ] && [ "$((10#$1))" -le "$NL_MAX_HOURS" ]; }

# nl_hours 1 -> "1 hour", nl_hours 24 -> "24 hours"
nl_hours() { [ "$1" = 1 ] && echo "1 hour" || echo "$1 hours"; }

# Ranks as online-go.com counts them: 30k = 0, 1k = 29, 1d = 30, 9d = 38.
nl_rank_number() { # 15k -> 15; fails on anything else
  [[ $1 =~ $NL_RE_RANK ]] || return 1
  local n=$((10#${BASH_REMATCH[1]}))
  if [ "${BASH_REMATCH[2]}" = k ]; then [ "$n" -ge 1 ] && [ "$n" -le 30 ] && echo $((30 - n))
  else [ "$n" -ge 1 ] && [ "$n" -le 9 ] && echo $((n + 29)); fi
}
nl_valid_go_size() { case $1 in 9|13|19) return 0 ;; esac; return 1; }
# A player's name: anything short on one line, minus characters that could confuse a file.
nl_valid_player() {
  [ -n "$1" ] && [ "${#1}" -le 60 ] || return 1
  case $1 in *[[:cntrl:]]*|*'|'*|*'"'*|*'/'*|*"\\"*) return 1 ;; esac
}

# "Semi-Pro" and "semi pro" are the same level: semipro
nl_level_key() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d ' -'; }

# LEVEL of Just Go and the stronger ones, A|B|C; fails when there's no such level.
nl_levels_from() {
  local rest="$NL_JUSTGO_LEVELS|" key
  key=$(nl_level_key "$1")
  while [ -n "$rest" ]; do
    if [ "$(nl_level_key "${rest%%|*}")" = "$key" ]; then echo "${rest%|}"; return; fi
    rest=${rest#*|}
  done
  return 1
}
nl_valid_jg_level() { case "|$(nl_levels_from "$NL_DEFAULT_JUSTGO_LEVEL")|" in *"|$1|"*) [ -n "$1" ] && [[ $1 != *"|"* ]] ;; *) return 1 ;; esac; }

nl_capital() { printf '%s%s\n' "$(printf '%s' "$1" | cut -c1 | tr '[:lower:]' '[:upper:]')" "${1#?}"; }

nl_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# key=value files: read one key (never sourced, so a file can't run code).
nl_get() { # FILE KEY [DEFAULT]
  local line val="${3-}"
  if [ -f "$1" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case $line in "$2="*) val=${line#*=} ;; esac
    done < "$1"
  fi
  printf '%s\n' "$val"
}

# nl_hm EPOCH -> "21:30"
nl_hm() { nl_fmt "$1" '%H:%M'; }

# nl_day_hm EPOCH -> "Friday 25 December at 21:30"
nl_day_hm() { nl_fmt "$1" '%A %d %B at %H:%M' | sed 's/^\([A-Za-z]*\) 0/\1 /'; }

# Members of a group from apps.txt, one per line; an app outside every group
# is itself.
nl_expand() { # NAME
  local line name list found=""
  if [ -f "$NL_SHARE/apps.txt" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case $line in '#'*|'') continue ;; esac
      name=${line%%:*}; list=${line#*:}
      if [ "$name" = "$1" ]; then
        found=1
        printf '%s\n' "$list" | tr ',' '\n' | sed 's/^ *//; s/ *$//' | grep -v '^$'
      fi
    done < "$NL_SHARE/apps.txt"
  fi
  [ -n "$found" ] || printf '%s\n' "$1"
}

nl_groups() {
  [ -f "$NL_SHARE/apps.txt" ] || return 0
  grep -v '^#' "$NL_SHARE/apps.txt" | grep ':' | sed 's/:.*//'
}

# Writes FILE from stdin in one step, so a reader never sees half a file.
nl_write() { # FILE MODE
  local tmp="$1.tmp.$$"
  cat > "$tmp" && chmod "$2" "$tmp" && mv -f "$tmp" "$1"
}
