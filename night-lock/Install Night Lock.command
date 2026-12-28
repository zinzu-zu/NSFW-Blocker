#!/bin/bash
# shellcheck disable=SC2016  # the backticks written to the README are Markdown
# Permanent: double-click this in Finder to install or update Night Lock.
# It installs:
#   - the background part, which closes the apps you picked every night
#     (runs as root, so it can't be switched off without an administrator)
#   - the Night Lock app in /Applications, to turn the lock on, postpone it,
#     add apps, or turn it off by typing random words, waiting or winning at Go
# It needs an administrator once. Running it again updates Night Lock and keeps
# your settings; the previous version goes to previous-builds.

if [ -z "${CLAUDE_WINDOW_LOG:-}" ] && [ -t 1 ] && [ -x /usr/bin/script ]; then
  _log="$HOME/Claude Projects/App Data/Logs/$(basename "$0" .command).log"
  if mkdir -p "${_log%/*}" 2>/dev/null; then
    if [ -f "$_log" ] && [ "$(wc -c < "$_log")" -gt 1000000 ]; then
      tail -c 500000 "$_log" > "$_log.tmp" && mv -f "$_log.tmp" "$_log"
    fi
    printf '\n===== %s, %s =====\n' "$(basename "$0")" "$(date '+%F %T')" >> "$_log"
    export CLAUDE_WINDOW_LOG="$_log"
    exec /usr/bin/script -q -a "$_log" /bin/bash "$0" "$@"
  fi
fi

cd "$(dirname "$0")" || exit 1
HERE=$(pwd)
say() { printf '%s\n' "$*"; }
bye() { say ""; read -n 1 -s -r -p "Press any key to close"; echo; exit "$1"; }

say "🐱 Night Lock: installing."
say ""

# 1. Are all the files here, unchanged?
if [ ! -f files.sha256 ] || ! shasum -a 256 -c --quiet files.sha256; then
  say "Some of Night Lock's files are missing or changed. Copy the whole Night Lock folder again."
  bye 1
fi

# 2. Folders in App Data (backed up): your history, and the logs.
DATA="$HOME/Claude Projects/App Data/Night Lock"
mkdir -p "$DATA" "$HOME/Claude Projects/App Data/Logs" "$HOME/Claude Projects/Scripts/previous-builds"
README="$HOME/Claude Projects/App Data/README.md"
touch "$README"
grep -q '^- `Night Lock/`' "$README" || \
  echo '- `Night Lock/`: history.txt, a record of when the night lock was turned on, postponed and turned off. (The settings themselves are root-only, in /Library/Application Support/Night Lock/private.)' >> "$README"
grep -q '^- `Logs/`' "$README" || \
  echo '- `Logs/`: what the installers printed, and run logs of background jobs, so Claude can read them.' >> "$README"

# 3. The administrator part.
say "Night Lock needs an administrator once, to install its background part."
if id -Gn | tr ' ' '\n' | grep -qx admin; then
  say "Type your Mac password (it doesn't show while you type), then press Enter."
  sudo /bin/bash "$HERE/install-root.sh" "$HERE" "$USER" "$HOME" || { say "The install didn't finish."; bye 1; }
else
  say "Your account isn't an administrator, so a window asks for an administrator's name and password."
  /usr/bin/osascript -e 'on run argv' \
    -e 'do shell script "/bin/bash " & quoted form of (item 1 of argv) & " " & quoted form of (item 2 of argv) & " " & quoted form of (item 3 of argv) & " " & quoted form of (item 4 of argv) with administrator privileges' \
    -e 'end run' "$HERE/install-root.sh" "$HERE" "$USER" "$HOME" || { say "The install didn't finish."; bye 1; }
fi

# 4. Quick test: the background part answers.
CLI="/Library/Application Support/Night Lock/bin/nightlock"
for _ in 1 2 3 4 5 6 7 8 9 10; do   # the first install makes the folder for requests a moment later
  [ -d "/Users/Shared/Night Lock/requests" ] && break
  sleep 1
done
say ""
answer=$("$CLI" ping)
if [ "$answer" = "Night Lock is awake." ]; then
  say "✅ Test passed. Night Lock says:"
  say ""
  "$CLI" status | sed 's/^/   /'
  if [ "$("$CLI" get enabled)$("$CLI" get method)" = 1go ]; then
    say ""
    say "A win at Go opens the lock. What Night Lock can see of your games:"
    player=$("$CLI" get go_user)
    if [ -n "$player" ]; then say "  • online-go.com: $("$CLI" check-player "$player")"; fi
    say "  • Just Go: $("$CLI" just-go-levels | sed "s/^Levels: /Its saved games are there. Levels you've played: /; s/|/, /g")"
  fi
else
  say "⚠️  $answer The reason may be in:"
  say "   ~/Claude Projects/App Data/Logs/Night Lock.log"
  bye 1
fi

say ""
say "Installed:"
say "  • Night Lock in your Applications folder (the sleeping cat)."
say "  • The background part, which runs at every startup."
say "Your history: ~/Claude Projects/App Data/Night Lock/history.txt"
say "To uninstall: turn the lock off first, then double-click \"Uninstall Night Lock.command\"."
say ""
if [ "$("$CLI" get enabled)" != 1 ]; then
  say "Next: open Night Lock and choose \"Turn on...\" to pick your apps, times and how turning it off works."
  read -r -p "Open Night Lock now? [y/n] " ans
  case $ans in y|Y|yes|Yes|s|S|sim|Sim) open "/Applications/Night Lock.app" ;; esac
fi
bye 0
