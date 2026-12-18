#!/bin/bash
# The part of the install that needs an administrator. "Install Night Lock.command"
# runs it with sudo (or asks for an admin's name and password). Don't run it by hand.
#   install-root.sh SOURCE_FOLDER USER HOME
set -eu
SRC=$1 OWNER=$2 OWNER_HOME=$3
DEST="/Library/Application Support/Night Lock"
APP="/Applications/Night Lock.app"
PLIST=/Library/LaunchDaemons/com.zinzu.nightlock.plist
STAMP=$(date +%Y-%m-%d-%H%M)
BACKUP="$OWNER_HOME/Claude Projects/Scripts/previous-builds/night-lock-$STAMP"

say() { printf '%s\n' "$*"; }

# 1. Stop the background job while its files change.
launchctl bootout system/com.zinzu.nightlock 2>/dev/null || true

# 2. Keep the previous build: it moves into previous-builds, nothing is deleted.
if [ -d "$DEST/bin" ] || [ -d "$APP" ]; then
  mkdir -p "$BACKUP"
  for p in "$DEST/bin" "$DEST/share" "$APP"; do
    if [ -e "$p" ]; then mv "$p" "$BACKUP/"; fi
  done
  chown -R "$OWNER" "$BACKUP"
  say "Saved the previous version in $BACKUP"
fi

# 3. The program, owned by root so it can't be edited without an administrator.
mkdir -p "$DEST"
cp -R "$SRC/bin" "$DEST/bin"
cp -R "$SRC/share" "$DEST/share"
chown -R root:wheel "$DEST"
chmod 755 "$DEST" "$DEST/bin" "$DEST/bin/"*
find "$DEST/share" -type d -exec chmod 755 {} +
find "$DEST/share" -type f -exec chmod 644 {} +
for png in "$DEST/share/art/"*.png; do
  sips -s format icns "$png" --out "${png%.png}.icns" > /dev/null 2>&1 \
    || say "Couldn't make a window icon from ${png##*/}; that window shows a plain icon."
done
mkdir -p "$DEST/private"
chmod 700 "$DEST/private"
printf 'user=%s\nhome=%s\n' "$OWNER" "$OWNER_HOME" > "$DEST/private/owner"
chmod 600 "$DEST/private/owner"

# 4. The app, with the sleeping cat as its icon.
BUILD_LOG="$OWNER_HOME/Claude Projects/App Data/Logs/Night Lock build.log"
tmp=$(mktemp -d)
if osacompile -o "$tmp/Night Lock.app" "$DEST/share/Night Lock.applescript" > "$BUILD_LOG" 2>&1; then
  res="$tmp/Night Lock.app/Contents/Resources"
  cp "$DEST/share/art/icon.icns" "$res/applet.icns" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$tmp/Night Lock.app/Contents/Info.plist" 2>/dev/null || true
  rm -f "$res/Assets.car"
  codesign --force --deep -s - "$tmp/Night Lock.app" >> "$BUILD_LOG" 2>&1 || true
  mv "$tmp/Night Lock.app" "$APP"
  touch "$APP"
  echo "Built $APP on $(date)" >> "$BUILD_LOG"
else
  say "Couldn't build the Night Lock app. The reason is in $BUILD_LOG"
fi
chown "$OWNER" "$BUILD_LOG" 2>/dev/null || true

# 5. Little Snitch: can Night Lock cut the apps' internet with it?
say ""
/bin/bash "$DEST/bin/nightlock-daemon" --test-littlesnitch || true
say ""

# 6. The background job, started now and at every startup.
cp "$DEST/share/com.zinzu.nightlock.plist" "$PLIST"
chown root:wheel "$PLIST"; chmod 644 "$PLIST"
launchctl bootstrap system "$PLIST"
say "Night Lock's background part is running."
