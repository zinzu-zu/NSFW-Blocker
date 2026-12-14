#!/bin/bash
# The part of the uninstall that needs an administrator. "Uninstall Night Lock.command"
# runs it. It refuses while the lock is on: turn it off in Night Lock first.
#   uninstall-root.sh TO_DELETE_FOLDER USER
set -eu
OUT=$1 OWNER=$2
DEST="/Library/Application Support/Night Lock"
if grep -qx 'enabled=1' "$DEST/private/state" 2>/dev/null; then
  echo "The lock is on. Open Night Lock and turn it off by typing the words first."
  exit 3
fi
launchctl bootout system/com.zinzu.nightlock 2>/dev/null || true
mkdir -p "$OUT"
for p in /Library/LaunchDaemons/com.zinzu.nightlock.plist "$DEST" "/Users/Shared/Night Lock" \
    "/Applications/Night Lock.app" "/Library/Logs/Night Lock.log" "/Library/Logs/Night Lock.log.1"; do
  if [ -e "$p" ]; then mv "$p" "$OUT/"; fi
done
chown -R "$OWNER" "$OUT"
echo "Night Lock is uninstalled. Its files are in $OUT for you to delete."
