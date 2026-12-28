# Night Lock

Night Lock puts the apps you pick to sleep every night on your Mac, from 21:30 until the morning. The reason you set it up: to bring your body back to Nature's rhythm, with light and work in the day and darkness and rest at night. Cats remind you of that along the way. 🐱🌙

## What it does

- **At 21:30 the apps lose their internet.** With Little Snitch on the Mac, the apps on your list stay open but can't connect until the morning; nothing is closed. Without Little Snitch, or if its night rules fail or get removed, the apps close instead, and reopening one closes it again with a small sleeping-cat note. Your choice of apps; the first time, Night Lock suggests all browsers, Telegram, WhatsApp, Signal, Claude and ChatGPT.
- **Three minutes to save your work.** When apps do have to close (no Little Snitch), before any app closes, a cat says "closing in 3 minutes, save anything you need", and the app closes three minutes later. An app you reopen after that, the same night, closes at once.
- **Two cat warnings before that.** At 21:00 and 21:25 a cat window says the lock is coming. They only show while you're using the Mac (keyboard or mouse touched in the last 2 minutes). If you come back to the Mac at 21:10, the 21:00 cat shows then.
- **Lights out.** At lock time a sleeping cat says goodnight.
- **Postpone by 1 hour, twice a week.** From 21:00 on, the warning window and the app have a "Postpone 1 hour" button. It works once a night and twice a week (weeks start on Monday). During the lock, a postpone gives you one hour from that moment.
- **Hard to turn off.** Turning the lock off means typing random words that Night Lock shows you, like Cold Turkey. You pick how many words (5 to 300) before you turn the lock on. The words can't be copied and pasted: they carry invisible characters, so only typing them works.
- **Or turn it off by waiting.** Instead of words, you can choose a wait (1 to 168 hours, 24 suggested) when you turn the lock on. Asking to turn it off then starts the wait, and the lock keeps working every night until the wait is over. You can change your mind any time with **Keep the lock**; asking again later starts the wait from the beginning.
- **Or open it by winning at Go.** A win opens the lock until 3 hours after the game; then it closes again by itself, with the cats warning you 30 and 5 minutes before. There's nothing to ask for first: Night Lock looks for a win every 30 seconds, and any game counts that ended since you turned the lock on. So a win at 20:15 moves tonight's start from 21:30 to 23:15, a win during the lock opens it within a minute, and another win while it's open starts the 3 hours over. You play on online-go.com or in Just Go, whichever you like: a win on either one opens every lock. You choose the smallest board that counts (9x9 suggested); handicap stones for you don't count. If you don't want the lock back, click **Turn it off for good** on the winning cat or in the app; otherwise it closes by itself. While it's open you can also change its settings, or close it again sooner.
  - **online-go.com:** you play the bot [amybot-beginner](https://online-go.com/player/605979/) (25k) on online-go.com; you give your player name when you turn the lock on (leave it empty to play only in Just Go). The game must be against that bot or one at least as strong, have no komi head start for you, take at most 12 hours, and end by points or resignation. Leave **Private** off, because Night Lock only sees your public games. During the lock your browsers can open online-go.com and nothing else (this needs Little Snitch). You can also play on another device: Night Lock notices that win too, within 5 minutes if nobody is using the Mac.
  - **Just Go**, the Steam game: you play the computer on the Mac, without internet, at the level you choose or a stronger one (Amateur suggested, and the least that counts). Night Lock reads the games Just Go saves in your Library.
- **Fixed while it is on.** While the lock is on (and not opened by a win), its times and the way to turn it off can't be changed, and apps can be added but not removed.
- **The morning end time** is 06:30 unless you pick another one when you turn the lock on.

## How the internet is cut

macOS has no built-in way to cut the internet of one app while others keep theirs; only a firewall app like Little Snitch can. Little Snitch can't switch rules on a timer, so Night Lock does it: at lock time it adds "deny all connections" rules for your apps to Little Snitch, checks them every minute, and takes them out in the morning. Your own Little Snitch rules stay as they are. If Little Snitch isn't there or refuses, Night Lock closes the apps instead.

For this, Little Snitch needs **Allow access via Terminal** turned on (Little Snitch › Settings › Security). The installer checks it with a test rule for a program that doesn't exist, and says whether it worked.

## Install

1. Put this folder in `~/Claude Projects/Scripts/Night Lock`.
2. Double-click **Install Night Lock.command**. If macOS won't open it the first time, right-click it and choose **Open**.
3. Type your Mac password when it asks. (If your account isn't an administrator, a window asks for an administrator's name and password.) It then says whether Little Snitch works with Night Lock and, if a win on online-go.com opens your lock, tries with real connections that your browsers will reach that site and nothing else.
4. Say **y** to open Night Lock, choose **Turn on...**, and pick your apps, the start and end times, and what turning it off takes: typing words or waiting, or a win at Go that opens it for 3 hours.

Running the installer again updates Night Lock and keeps your settings. The previous version moves to `~/Claude Projects/Scripts/previous-builds/night-lock-<date>`.

## Using it

Open **Night Lock** from Applications (the cat in a nightcap). It shows what the lock is doing and lets you:

- **Turn on...** (when it's off): pick the apps, the times, and what turning it off takes: typing words, waiting some hours, or a win at Go that opens it for 3 hours.
- **Postpone tonight's lock by 1 hour** (from 21:00, when you have postpones left).
- **Add an app to the lock**: one of the groups, or any app with "Another app...".
- **Turn the lock off (type the words)**: a window with the words opens. Type them, then click **Turn it off**. Pressing Enter keeps the lock. If a word is wrong, the window opens again with the same words and your typing still in the box, and it says which word to fix.
- **Turn the lock off (wait 24 hours)**, if you chose waiting: starts the wait and says when it ends. A cat tells you when the lock is off.
- **Open the lock for 3 hours (win a game of Go)**, if you chose Go: says what counts, with a button for Just Go and one for the bot's page (**Challenge** starts a game there). You can also go and play without this. After a game that didn't count, Night Lock's window says why.
- **Keep the lock (never mind)**, during the wait: cancels it.
- **Turn it off for good**, **Close the lock again now** and **Change the settings...**, during the 3 hours after a win.

## Where things are

- The program: `/Library/Application Support/Night Lock/` (root only, so it can't be edited without an administrator). Its settings are in `private/` there.
- The background part: `/Library/LaunchDaemons/com.zinzu.nightlock.plist`. It starts with the Mac and restarts itself if stopped.
- The app: `/Applications/Night Lock.app`.
- Your history (on, off, postpones): `~/Claude Projects/App Data/Night Lock/history.txt`. It's backed up with the rest of App Data.
- The run log: `/Library/Logs/Night Lock.log`, also visible as `~/Claude Projects/App Data/Logs/Night Lock.log`.
- The app groups (which apps "All browsers" means): `share/apps.txt`. Add a browser there and run the installer again.

## Uninstall

Turn the lock off first (by typing the words, waiting, or winning at Go and clicking **Turn it off for good**), then double-click **Uninstall Night Lock.command**. Nothing is deleted: the files move into a `to_delete` folder next to it, for you to empty. While the lock is on, the uninstaller refuses.

## Limits, honestly

- An administrator can always remove the lock from Terminal. If someone else holds the admin password (like the Reddit lock's setup), the lock is as strong as that password.
- Changing the Mac's clock or time zone needs an administrator too, but it would move the lock and shorten a wait.
- Only the listed apps lose their internet. A web page inside another app (for example a link opened in a mail app's preview) doesn't.
- Nobody can tell whether you copied the moves from a strong Go program. A win on online-go.com only opens the lock while that site works. During the lock its own sign-in works, but signing in with Google or another site doesn't, so sign in before.
- Just Go is easier to cheat than online-go.com, and it always counts. Its saved games are plain files you could edit, and it can suggest moves while you play.
- macOS protects some apps' folders in your Library from other programs, and Apple can add to that list. If Just Go ever gets on it, Night Lock can't see your wins there and says so; play on online-go.com then.
- Little Snitch's own on/off switch for its network filter can't be seen by Night Lock. If you switch the filter off, the rules are still there but do nothing until you switch it on again.
- A browser that isn't in `share/apps.txt` isn't covered by "All browsers"; add it with "Another app...".

## For Claude: how it fits together

- `bin/nightlock-daemon`: the background job (root, launchd, every 3 seconds). Reads requests, adds and removes the Little Snitch rules, closes apps only without Little Snitch (a three-minute warning, then TERM, then KILL after 5 seconds), shows the cat windows, writes the status. All the rules live here.
- `share/ls-rules.js`: edits the JSON that `littlesnitch export-model` writes (adds or removes the rules whose notes are Night Lock's) for `restore-model`, and checks that Little Snitch kept them. Runs as JavaScript for Automation on the Mac, and with node in the tests. Copies of Little Snitch's rules before each change are in `private/littlesnitch/`.
- `share/go-check.js`: reads online-go.com's public answers (`/api/v1/players` and `/players/ID/games/`) and decides whether a win counts. It does the same for Just Go's saved games (`~/Library/Application Support/com.Studio-Amateur.JustGo/RecentGames/match_<seconds>.sav`: JSON, except that a repeated pass is a bare `$iref:12`; `GameMode` 0 is a plain game against the computer, `GameResult` 1 means black won and 2 white). Same two ways of running.
- `bin/nightlock`: the helper the app calls (runs as the user). It can only drop requests in `/Users/Shared/Night Lock/requests`; the daemon checks each one. The words for turning off never leave the daemon: it shows them itself and compares what was typed.
- `bin/nightlock-lib.sh`: settings (all constants at the top) and shared helpers. Bash 3.2, since that's the macOS bash.
- `share/Night Lock.applescript`: the app, compiled by the installer with `osacompile`. `share/dialog.applescript`: the cat windows. Both are plain ASCII; text with emoji arrives as arguments.
- `share/art/`: the cats, drawn by `tools/make_cats.py` (Pillow). The installer turns them into `.icns` with `sips`.
- `test/`: runs the daemon one pass at a time with a fake clock, fake processes, fake windows and a fake Little Snitch. `bash test/run.sh` runs every file at the same time (about 40 seconds); each one also works alone. Set `NIGHTLOCK_TEST_BASH` to a bash 3.2 to test like macOS. `shellcheck -x` must pass.

### Decisions

- **Apps are closed, not cut off from the internet** (2026-12-14): see above. A real per-app internet cut needs a signed Network Extension (a paid Apple developer account) or a third-party firewall.
- **Little Snitch cuts the internet, closing is the backup** (2026-12-18, owner's choice): the owner has Little Snitch, so the apps stay open offline; closing covers Little Snitch missing, refusing, or its rules being deleted.
- **No closing at all while Little Snitch works** (2026-12-18, owner's ask): apps open at lock time stay open too. A connection an app already had open may last until it drops by itself; new ones are blocked. A copy of an app in another folder gets its own rule instead of being closed. Typing the words takes the rules out on the same pass.
- **Three minutes' warning before any app closes** (2026-12-18, owner's ask, first one minute, then three): so nothing unsaved is lost.
- **Turning off by words or by waiting, one of the two** (2026-12-24, owner's ask): chosen when the lock is turned on, so it can't be swapped for the easier one on a weak evening. The wait counts real time, also while the Mac sleeps or is off.
- **Winning at Go is checked on online-go.com** (2026-12-27, owner's ask): its public records say who won, against which bot and when, so nothing on the Mac can fake a win. The bot is amybot-beginner (2026-12-28, owner's choice). Bots at least as strong count too, so the lock can still be turned off if that one is away; a bot may be one rank weaker, since ranks move from day to day.
- **Or in Just Go; both always count** (2026-12-28, owner's ask): at first one of the two was picked when turning the lock on, but the owner wants a win on either to open any active lock. So there's one board size for both, a lock turned on before this change counts both too, and one that can't be read never gets in the way of the other. Just Go works offline and needs no account, but its proof is weaker (see Limits). Amateur on 9x9 is the least that counts (owner's choice). The files name the level without saying how strong it is, so the order is in `NL_JUSTGO_LEVELS`; a level that isn't listed there never counts. Without a player name for online-go.com, the lock only turns on when Just Go's saved games are there, so there is always a way to open it. The files don't say which side is you: the computer's side is the one named after a level, so a win still counts after you change your name there, and naming yourself after a level doesn't help.
- **A win at Go opens the lock for 3 hours, and stays off only if you click** (2026-12-28, owner's ask): inside, the lock stays on and only tonight's start moves, as with a postpone, so the warnings and Little Snitch need nothing extra. In those hours one click turns it off for good (owner's ask, the same day), or the settings can be changed. `NL_GO_OPEN_HOURS` sets the length.
- **Any win counts, without asking first** (2026-12-28): at first only games started after choosing "Open the lock" counted, and the owner's very first game would have been ignored. Now the job keeps looking, and what stops a win from being saved up is the clock: it's worth 3 hours from the end of the game, once. A game on online-go.com may take 12 hours at most, so an almost-won one can't be kept for later either.
- **online-go.com stays open for the browsers during the whole lock** (2026-12-28), when you gave a player name for that site: a rule for that one domain, next to the "block everything" rule. If Little Snitch doesn't keep it exactly like that, the site is blocked too rather than anything else let through.
- **Windows are AppleScript dialogs, not SwiftUI** (2026-12-14): they're Apple's own windows, need no compiler on the Mac, and could be built and tested from the cloud without a Mac. A SwiftUI version could replace them later if the dialogs feel too plain.
- **Requests go through a shared folder, decisions stay in the root job** (2026-12-14): the app never needs an admin password after the install, and nothing the user can write changes the lock except through the daemon's checks.
