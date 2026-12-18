#!/bin/bash
# Writes files.sha256, the list the installer checks before it changes anything.
# Run it after changing any file in bin/, share/ or the *-root.sh scripts.
set -eu
cd "$(dirname "$0")/.."
find bin share install-root.sh uninstall-root.sh -type f ! -name '.DS_Store' | LC_ALL=C sort \
  | while IFS= read -r f; do sha256sum "$f"; done > files.sha256
