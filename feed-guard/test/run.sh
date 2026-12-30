#!/usr/bin/env bash
# Runs the off-phone tests: address bar reading, marker, cover decision, app rules,
# colour rules and switches, the accessibility services list, banking mode, signature pins and the morning news block.
# Needs only a JDK (8 or newer).
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
SRC="$HERE/src/io/github/zinzuzu/feedguard"
javac -d "$OUT" \
  "$SRC/UrlText.java" "$SRC/MarkerText.java" "$SRC/CoverDecision.java" "$SRC/AppRules.java" \
  "$SRC/ColorRules.java" "$SRC/ColorDecision.java" "$SRC/ServiceList.java" "$SRC/Pins.java" "$SRC/BankRules.java" "$SRC/NewsRules.java" \
  "$HERE/test/io/github/zinzuzu/feedguard/LogicTest.java"
java -Dfeedguard.dir="$HERE" -cp "$OUT" io.github.zinzuzu.feedguard.LogicTest
