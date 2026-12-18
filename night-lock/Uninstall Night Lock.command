#!/bin/bash
# Permanent: double-click this in Finder to uninstall Night Lock. It only works
# while the lock is off: turn it off in the Night Lock app (by typing the
# words) first. Nothing is deleted: the files move into a to_delete folder
# next to this file, for you to empty. Your history in App Data stays.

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

[ -f "$HERE/uninstall-root.sh" ] || { say "uninstall-root.sh is missing: copy the whole Night Lock folder again."; bye 1; }
if [ "$(nl=$(cat "/Users/Shared/Night Lock/status" 2>/dev/null); printf '%s\n' "$nl" | grep -c '^enabled=1$')" != 0 ]; then
  say "🐱 The night lock is on, so it can't be uninstalled."
  say "Open Night Lock, choose \"Turn the lock off\", type the words, then run this again."
  bye 1
fi
OUT="$HERE/to_delete/night-lock-$(date +%Y-%m-%d-%H%M)"
say "Uninstalling Night Lock needs an administrator."
if id -Gn | tr ' ' '\n' | grep -qx admin; then
  sudo /bin/bash "$HERE/uninstall-root.sh" "$OUT" "$USER" || bye 1
else
  /usr/bin/osascript -e 'on run argv' \
    -e 'do shell script "/bin/bash " & quoted form of (item 1 of argv) & " " & quoted form of (item 2 of argv) & " " & quoted form of (item 3 of argv) with administrator privileges' \
    -e 'end run' "$HERE/uninstall-root.sh" "$OUT" "$USER" || bye 1
fi
bye 0
