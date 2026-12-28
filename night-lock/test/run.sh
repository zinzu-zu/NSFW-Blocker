#!/bin/bash
# Runs all of Night Lock's tests, the files at the same time:  bash test/run.sh
# One file works on its own too:  bash test/online-go.sh
# Set NIGHTLOCK_TEST_BASH to a bash 3.2 to test like macOS.
cd "$(dirname "$0")" || exit 1
files="lock little-snitch go-reader online-go just-go both-go"
out=$(mktemp -d); failed=0
for f in $files; do
  { bash "$f.sh" > "$out/$f" 2>&1 || : > "$out/failed"; } &
done
wait
[ -e "$out/failed" ] && failed=1
for f in $files; do printf '\n== %s\n' "$f"; cat "$out/$f"; done
cat "$out"/* | awk '/^ok / { p++ } /^FAIL / { q++ } END { printf "\nAll files: %d of %d checks passed.\n", p, p + q }'
rm -rf "$out"
exit "$failed"
