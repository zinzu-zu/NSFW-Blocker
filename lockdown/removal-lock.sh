#!/bin/bash
# The profile's removal password. System Settings asks for it before it lets
# anyone remove the NSFW Blocker profile, and this only gives it to you after
# you type words or wait some hours, whichever was picked when it was locked.
#
#   lockdown.sh loads this file to make the password and install the profile.
#   "Get the removal password.command" runs the installed copy, as root.
#
# It guards System Settings only (owner's choice, 2026-12-25): on macOS 27 an
# administrator can still remove the profile from Terminal without the password.
# Written for the bash 3.2 that comes with macOS.

# ---- Settings ---------------------------------------------------------------
RL_LIB="${RL_LIB:-/Library/Application Support/nsfw-blocker}"
RL_PRIV="$RL_LIB/private"          # root only
RL_PASSWORDS="$RL_PRIV/passwords"  # one "date password" a line, newest last; lines are only added
RL_STATE="$RL_PRIV/state"          # key=value, see rl_save
RL_ID="local.redditnsfwblocker"
RL_DEFAULT_PRICE=24h               # 24h = wait 24 hours, 30 = type 30 words
RL_MIN_WORDS=5
RL_MAX_WORDS=300
RL_MAX_HOURS=168                   # a week
RL_INSTALL_CHECKS=200              # looks this often, 3 seconds apart, for the new profile

# ---- State ------------------------------------------------------------------
rl_get() { # KEY DEFAULT (read line by line, never run as code)
  local line val="$2"
  if [[ -f "$RL_STATE" ]]; then
    while IFS= read -r line; do
      case "$line" in "$1="*) val="${line#*=}" ;; esac
    done < "$RL_STATE"
  fi
  printf '%s\n' "$val"
}

rl_save() { # PRICE REVEALED UNLOCK_AT
  local tmp="$RL_STATE.tmp.$$"
  (umask 077; printf 'price=%s\nrevealed=%s\nunlock_at=%s\n' "$1" "$2" "$3" > "$tmp")
  mv -f "$tmp" "$RL_STATE"
}

rl_last_password() { if [[ -s "$RL_PASSWORDS" ]]; then tail -n 1 "$RL_PASSWORDS" | cut -d' ' -f2; fi; }

rl_now() { printf '%s\n' "${RL_NOW:-$(date +%s)}"; }
rl_when() { date -r "$1" '+%A %d %B at %H:%M' 2>/dev/null || date -d "@$1" '+%A %d %B at %H:%M'; }

# "24H" -> 24h, "030" -> 30; fails on anything outside the limits.
rl_price() {
  local p n
  p="$(printf '%s' "$1" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
  n="${p%h}"
  [[ "$n" =~ ^[0-9]{1,4}$ ]] || return 1
  n=$((10#$n))
  if [[ "$p" == *h ]]; then
    [[ "$n" -ge 1 && "$n" -le "$RL_MAX_HOURS" ]] && printf '%sh\n' "$n"
  else
    [[ "$n" -ge "$RL_MIN_WORDS" && "$n" -le "$RL_MAX_WORDS" ]] && printf '%s\n' "$n"
  fi
}

rl_price_text() {
  case "$1" in
    1h) echo "waiting 1 hour" ;;
    *h) echo "waiting ${1%h} hours" ;;
    *) echo "typing $1 words" ;;
  esac
}

# ---- Making the password (lockdown.sh) --------------------------------------
# Sets RL_PASSWORD. A password you haven't been shown yet is kept, together with
# what it costs to see it, so running lockdown.sh again can't make it cheaper.
rl_prepare() {
  local answer price
  mkdir -p "$RL_PRIV"; chmod 700 "$RL_PRIV"
  if [[ -s "$RL_PASSWORDS" && "$(rl_get revealed 0)" == 0 ]]; then
    RL_PASSWORD="$(rl_last_password)"
    echo "Keeping the removal password you have. You get it by $(rl_price_text "$(rl_get price "$RL_DEFAULT_PRICE")")."
    return 0
  fi
  echo "The profile gets a removal password, which System Settings asks for."
  echo "How should you get it back later? Type a number of words to type ($RL_MIN_WORDS to $RL_MAX_WORDS, like 100)"
  echo "or a number of hours to wait (1h to ${RL_MAX_HOURS}h, like 48h)."
  while :; do
    if ! read -r -p "Words or hours (Enter for $RL_DEFAULT_PRICE): " answer; then answer=""; fi
    if price="$(rl_price "${answer:-$RL_DEFAULT_PRICE}")"; then break; fi
    echo "Type a number like 100 for words, or like 48h for hours."
  done
  RL_PASSWORD="$(uuidgen | tr -d '-' | tr '[:upper:]' '[:lower:]' | cut -c1-12 | sed 's/\(....\)\(....\)/\1-\2-/')"
  [[ "$RL_PASSWORD" =~ ^[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}$ ]] || { echo "Couldn't make a password."; return 1; }
  (umask 077; printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M')" "$RL_PASSWORD" >> "$RL_PASSWORDS")
  rl_save "$price" 0 0
  echo "Set: you get the password by $(rl_price_text "$price")."
}

rl_profiles() {
  { profiles show -all; profiles show -all -output stdout-xml; profiles list -all; } 2>/dev/null || true
}
rl_installed() { [[ "$(rl_profiles)" == *"$1"* ]]; }  # a profile's identifier or UUID

# Opens the profile, waits until it's installed, and moves the file (it holds
# the password) to the root-only folder, also when you stop halfway.
rl_install() { # FILE UUID OLD_PASSWORD(empty if none)
  local i=0
  RL_FILE="$1"
  trap 'rl_put_away' EXIT
  trap 'exit 130' INT TERM
  # A new profile doesn't replace one that has a removal password, so the old
  # one goes first. The one from before removal passwords is simply replaced.
  if [[ -n "$3" ]] && rl_installed "$RL_ID"; then
    echo "Taking the old profile off, to put the new one in its place."
    profiles remove -identifier "$RL_ID" -password "$3" || true
  fi
  open "$RL_FILE"
  echo "Waiting for you to install it. (If it's installed and this doesn't notice, press Enter.)"
  while ! rl_installed "$2"; do
    i=$((i + 1))
    [[ "$i" -lt "$RL_INSTALL_CHECKS" ]] || break
    if read -r -t 3; then break; fi
  done
  if rl_installed "$2"; then
    echo "Installed. NSFW Blocker can't be removed in System Settings without its password now."
  elif rl_installed "$RL_ID"; then
    echo "NSFW Blocker is installed, but I couldn't see that it's the new one."
    echo "Check: click it in Device Management and try to remove it. It should ask for a removal password."
  else
    echo "NSFW Blocker ISN'T INSTALLED, so nothing is blocked now. Run this again and install it."
    return 1
  fi
}
rl_put_away() {
  [[ -f "$RL_FILE" ]] || return 0
  mv -f "$RL_FILE" "$RL_PRIV/nsfw-blocker.mobileconfig"
  chmod 600 "$RL_PRIV/nsfw-blocker.mobileconfig"
}

# ---- Getting the password back ----------------------------------------------
rl_type_words() { # N: one word at a time, so there's nothing to copy and paste
  local n="$1" i=1 count word typed
  count="$(grep -c . "$RL_LIB/words.txt")" || return 1
  echo "Type $n words, one at a time. Press Control-C to stop and keep the lock."
  while [[ "$i" -le "$n" ]]; do
    word="$(sed -n "$((RANDOM % count + 1))p" "$RL_LIB/words.txt")"
    while :; do
      printf '\n%s of %s:  %s\n' "$i" "$n" "$word"
      read -r -p "> " typed || return 1
      typed="$(printf '%s' "$typed" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
      [[ "$typed" == "$word" ]] && break
      echo "Not quite, try that one again."
    done
    i=$((i + 1))
  done
}

rl_show() {
  local count
  echo
  echo "The removal password:   $(rl_last_password)"
  echo
  echo "In System Settings > General > Device Management, select NSFW Blocker and click"
  echo "the minus button. Your Mac password and this removal password are two separate things."
  count="$(grep -c . "$RL_PASSWORDS")"
  if [[ "$count" -gt 1 ]]; then
    echo "If it's refused, the profile still has the one before: $(tail -n 2 "$RL_PASSWORDS" | head -n 1 | cut -d' ' -f2)"
  fi
  echo "Now that you've seen it, it no longer protects much. To lock again with a new one,"
  echo "run  sudo bash lockdown.sh  in the blocker's lockdown folder."
}

rl_main() {
  local price at now answer
  if [[ ! -s "$RL_PASSWORDS" ]]; then echo "NSFW Blocker has no removal password yet. Run lockdown.sh first."; return 1; fi
  if [[ "$(rl_get revealed 0)" == 1 ]]; then rl_show; return 0; fi
  # A missing or damaged setting falls back to the normal wait, never to "free".
  price="$(rl_price "$(rl_get price "$RL_DEFAULT_PRICE")")" || price="$RL_DEFAULT_PRICE"
  at="$(rl_get unlock_at 0)"; now="$(rl_now)"
  [[ "$at" =~ ^[0-9]+$ ]] || at=0
  if [[ "$price" != *h ]]; then
    rl_type_words "$price" || { echo; echo "Stopped. The lock stays."; return 1; }
  elif [[ "$at" == 0 ]]; then
    read -r -p "You get the password by $(rl_price_text "$price"). Start the wait now? (y/n) " answer || answer=n
    case "$answer" in
      y|Y) at=$((now + ${price%h} * 3600)); rl_save "$price" 0 "$at"
           echo "Started. Open this again after $(rl_when "$at") to get the password. Until then nothing changes." ;;
      *) echo "Nothing changed. The lock stays." ;;
    esac
    return 0
  elif [[ "$now" -lt "$at" ]]; then
    echo "Not yet: you get the password after $(rl_when "$at")."
    read -r -p "Type  keep  to cancel the wait and keep the lock, or press Enter to go on waiting: " answer || answer=""
    if [[ "$answer" == keep ]]; then rl_save "$price" 0 0; echo "Cancelled. The lock stays, and a new wait starts from the beginning."; fi
    return 0
  fi
  rl_save "$price" 1 0
  rl_show
}

# Run directly (not loaded by lockdown.sh or the tests).
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -u
  if [[ $EUID -ne 0 ]]; then echo "Open \"Get the removal password.command\" instead."; exit 1; fi
  rl_main
fi
