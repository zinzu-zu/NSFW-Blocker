#!/bin/bash
# Permanent: double-click this when you want to remove the NSFW Blocker profile.
# It gives you the profile's removal password after you type words or wait, as
# you picked when you locked it. It runs the installed copy, which only an
# administrator can change.
# Unlike other .command files, it doesn't save its window to App Data/Logs,
# because the password would end up in that log.
TOOL="/Library/Application Support/nsfw-blocker/removal-lock.sh"
if [ -f "$TOOL" ]; then
  echo "Type your Mac password (it doesn't show while you type), then press Enter."
  sudo /bin/bash "$TOOL"
else
  echo "NSFW Blocker has no removal password yet. Run  sudo bash lockdown.sh  in the lockdown folder first."
fi
echo
read -n 1 -s -r -p "Press any key to close"
echo
