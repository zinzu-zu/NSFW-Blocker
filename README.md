# NSFW Blocker

A browser extension for Firefox (Mac and Android) and Edge that keeps adult content off Reddit, plus files to lock it so it can't be switched off on a whim.

## What it blocks

- **Adult-only subreddits and profiles.** Any `r/...` or `u/...` page that Reddit marks as over-18 (checked through Reddit's own `about.json`) is replaced with a "blocked" page. Typing the address, following a link, and new Reddit's in-page navigation are all caught. Multireddits (`r/a+b`) are checked one by one.
- **The home feed.** On the front page (and `/best`, `/hot`, `/new`, `/top`), as well as on `r/popular` and `r/all`, the posts are hidden. In their place is a small box with a Reddit search field. Everything else still works as normal: subreddits, posts, comments, search and profiles. To allow `r/popular` and `r/all` again, set `HIDE_POPULAR_AND_ALL = false` in `content.js`.
- **Instagram's feeds.** The home feed, Explore and the Reels tab are hidden. In their place is a box with a **Search Instagram** button, a username field and a link to your messages. The button opens Instagram's own search page, with the Explore grid under the search box hidden, so only the results show. Hashtag and place pages are covered too, since they're grids of posts. Profiles, messages, stories, search, and single posts or reels opened from a message all still work, and so does Accounts Center (Meta's account settings). The Instagram app isn't covered, only instagram.com in Firefox. On Android, Feed Guard pauses the app instead.
- **Facebook's feeds.** The news feed (`/` and `/home.php`), Watch, the Reels tab and the groups feed are hidden. In their place is a box with a search field and links to your messages, your groups, Marketplace and your profile. Messages, single groups, profiles, pages, Marketplace, notifications, search, and single posts, videos and reels all still work. This is for facebook.com in Firefox on the Mac; the Android setup doesn't cover Facebook. Messenger.com isn't touched.
- **Ten minutes of feed every week.** The feed box on Instagram and Facebook has an "Open the feed for 10 minutes" button. You choose when; it asks once more before starting. Both feeds then open for 10 minutes, with a countdown at the top, and close again by themselves. The next 10 minutes come 7 days after you started, and until then the box shows the date. The add-on keeps the time, so each browser (Firefox on the Mac, Firefox on the phone) has its own pass.
- **NSFW posts everywhere else, including search**, on new Reddit and old Reddit. Posts carrying Reddit's NSFW flag are hidden. Posts from an adult-only subreddit are also hidden even when nobody tagged the post.
- **Reddit's "are you over 18?" gate** (`/over18`) and `r/randnsfw`.
- **Adult media hosts** (redgifs, erome, pornhub, onlyfans and about 25 others in `extension/rules.json`). These are blocked everywhere in the browser, not just on Reddit: pages redirect to the blocked page, and embedded images and videos don't load.
- **Tor.** It gets past the DNS filter and every browser block, so it's kept closed. On the Mac, Tor Guard closes Tor Browser, Orbot and the `tor` program within a few seconds of opening, and Tor's download site is blocked in every browser the lock covers. On the phone, Feed Guard pauses Tor Browser, Orbot, Tor VPN and InviZible Pro.

## What it can't catch

- Explicit posts that weren't tagged NSFW, in subreddits that aren't marked adult-only.
- The Reddit app, and Chrome on Android, where extensions don't run. Reddit's own setting covers those, as described below.
- Tor on the Mac if someone installs a copy whose program has been renamed, and, everywhere, other tools that get past the filters, such as VPNs. On the phone, OwnDroid's VPN restriction covers those.
- Browsers the profile doesn't know about, like Opera, Vivaldi or Arc. (Safari is covered: Reddit is blocked there completely, see below.)
- If Reddit refuses to answer (rate limit, private or banned subreddit), the extension falls back to the subreddit's name (`nsfw`, `gonewild`, `porn`, `hentai` and similar) and checks again an hour later.

## Mac: how it's locked in

The lock is one macOS configuration profile, installed at the system level, so only an administrator can remove it. A small background job, Tor Guard, is installed next to it. Together they do six things, and don't touch any DNS settings:

1. **Firefox force-installs the extension.** Firefox installs it by itself, the Remove and Disable buttons go away, and it applies to every profile. Policies are keyed by app, so a second copy of Firefox in your Downloads folder gets them too.
2. **Chrome, Brave and Chromium block Reddit completely.** On a Mac without device management, those browsers only force-install extensions from the Chrome Web Store, which charges $5. Blocking Reddit in them is free and leaves no way around the filter, since Reddit then only opens in Firefox. Edge works the same way, unless you publish the extension to Microsoft's free Edge Add-ons store. In that case Edge force-installs it like Firefox does.
3. **Safari blocks Reddit completely.** Safari can't be made to keep an extension switched on, so it gets the same treatment as Chrome: Reddit, Instagram and Facebook won't open there, and the same goes for Chrome, Brave, Chromium and Edge (Edge only if it doesn't have the extension). This isn't a choice in `lockdown.sh`; it's always on. Messenger.com stays open everywhere. It uses Apple's own web filter, the one behind Screen Time, which also blocks adult sites it recognises and the adult media hosts in `extension/rules.json`. That filter turns off Safari's private windows, and it isn't on a passcode you could reset with your Apple Account: removing it needs the admin password.
4. **Firefox keeps private windows; nothing else does.** The extension runs inside Firefox's private windows too, so they're filtered the same way. In Chrome, Brave, Chromium and Edge, private windows, Guest mode, new profiles and Brave's Tor windows are turned off. In Firefox, Troubleshoot Mode, `about:profiles` and `about:config` are blocked, because each of those can start Firefox without the extension. Firefox's developer tools (including `about:debugging`) are turned off too, so the add-on's settings, like the date of your last 10-minute feed pass, can't be edited.
5. **Removing the profile takes a removal password.** System Settings asks for it on top of your Mac password. The lock makes the password itself and only shows it after you type random words or wait some hours, whichever you picked (`lockdown/removal-lock.sh`). **What it doesn't stop:** an administrator can still remove the profile with a command in Terminal, without that password (tested on macOS 27.0.1, 25 December 2026). Closing that gap takes a Standard everyday account, with the admin password somewhere you can't reach on a whim.
6. **Tor Guard closes Tor.** A profile can't stop an app from running, so a background job that belongs to the system (`lockdown/tor-guard`) looks every 2 seconds and closes Tor Browser, under any app name, Orbot, and the `tor` and `arti` programs, for example from Homebrew. It deletes nothing, shows a short note saying why, and writes what it closed to `/Library/Logs/Tor Guard.log`. Stopping it needs the admin password. The profile also blocks torproject.org and its two mirrors in Firefox, Safari, Chrome, Brave, Chromium and Edge.

## Mac setup

**1. Get the Firefox add-on signed by Mozilla.** It's free. Firefox only installs signed add-ons.
- Go to [addons.mozilla.org/developers](https://addons.mozilla.org/developers/addon/submit/distribution) and upload `extension-upload.zip`.
- Choose **On this site**. That lists the add-on publicly, which you need for Firefox on Android, and gives you a short name ("slug") for its page. The listed version goes through Mozilla's review first.
- If you only want it on the Mac, choose **On your own** instead. Signing is then automatic. Download the signed `.xpi` and put it next to this README. Its file name doesn't matter: the scripts use the signed `.xpi` with the highest version.

**2. (Optional, free) Publish to Microsoft Edge Add-ons, if you want Reddit filtered in Edge rather than blocked.**
- Upload `extension-upload.zip` at [Partner Center](https://partner.microsoft.com/dashboard/microsoftedge/overview). There's no fee.
- Choose **Hidden** visibility, and copy the extension ID once it's approved.

**3. Build and install the profile.**
- Open Terminal in the `lockdown` folder and run `sudo bash lockdown.sh`.
- Enter the add-on slug, or press Enter to use the `.xpi`. Then enter the Edge Add-ons ID, or press Enter to skip.
- Pick how you'll get the removal password back: a number of words to type (like `100`) or hours to wait (like `48h`). Enter means 24 hours.
- The script builds the profile and opens it.
- Go to **System Settings > General > Device Management** (on older macOS, Privacy & Security > Profiles), double-click **NSFW Blocker** and click **Install**. Leave the Terminal window open until it says **Installed**.

**4. Check it worked.** Quit and reopen your browsers.
- In Firefox, `about:policies` should list the policies, and on `about:addons` the blocker should have no Remove option.
- In Chrome, `chrome://policy` should list them, and reddit.com should show Chrome's "blocked by your organization" page.
- In Firefox, `reddit.com/r/gonewild` should show the blocked page, in a normal window and in a private window (File > New Private Window).
- In Safari, reddit.com should show "You cannot browse this page", and File should have no New Private Window.

**5. (Optional) Close the Terminal gap.** In System Settings > Users & Groups, create a separate admin account whose password you can't reach on a whim. Then turn off **Allow this user to administer this computer** for your own account.

## Android

Android doesn't let an adult's phone be locked by someone else without device-management tools, so the phone plan is mostly filtering rather than a hard lock. Your existing DNS still covers the rest of the phone.

1. **Firefox with the extension.** Once the add-on is listed on addons.mozilla.org (step 1 above, **On this site**), open its page in Firefox for Android and tap **Add to Firefox**. This gives you the same Reddit filtering as on the Mac.
2. **Reddit's own setting.** In Reddit, go to Settings > Account settings > Content and turn off **Show mature (18+) content**. Reddit then filters NSFW on its side, in the Reddit app and in Chrome, as long as you're logged in. Deleting the Reddit app and using Reddit in Firefox is stronger still.
3. **Making it hard to undo.** Firefox for Android can't lock an add-on, so the phone uses **Feed Guard** ([`feed-guard/`](feed-guard/README.md)), a small app that works with OwnDroid as the phone's device owner:
   - Instagram and Reddit only open in Firefox while the add-on is running on the page. From version 1.2.0 the add-on puts an invisible marker on those pages (`guard-marker.js` and `guard-marker.css`), and Feed Guard covers the page when the marker is missing.
   - Other browsers, and the Instagram and Reddit apps, are paused when they're installed.
   - Turning Feed Guard off pauses Firefox.
   The full phone setup, including the code that locks OwnDroid, sealed on the Mac by [`owndroid-key`](owndroid-key/README.md), is in the "Tighter Android lock" guide. For a new or reset phone, [`phone-kit`](phone-kit/README.md) does that setup from the Mac over USB, with your settings in one file.

## Other deeper options I considered

- **Hosts file blocklist.** It's admin-only to edit, but it adds little over the DNS filter you already have.
- **A local filtering proxy with HTTPS inspection.** It could filter Reddit in every app, but it needs a root certificate installed. It breaks apps that pin their certificates, including the Reddit app, and it weakens the device's security.

## Adding Safari to a Mac that's already locked

If you installed the lock before Safari was part of it, you install the profile again. The new one replaces the old one (same name), so your friend types the admin password once.

1. Back up the current folder first: copy everything except `previous-builds` into `previous-builds/nsfw-blocker-<YYYY-MM-DD-HHMM>` inside the blocker's folder.
2. Replace `lockdown/lockdown.sh` and `README.md` in the blocker's folder with the new ones.
3. Your friend runs `sudo bash lockdown.sh` in the `lockdown` folder and gives the same answers as last time (the add-on slug, or Enter for the `.xpi`).
4. In **System Settings > General > Device Management**, click **NSFW Blocker** and **Install**, and your friend enters the admin password.
5. Quit Safari and Firefox with Cmd+Q, open them again, and do the checks in step 4 of the setup.
6. If you'd set Limit Adult Websites in Screen Time before, you can leave it; the profile does the same job and can't be reset with your Apple Account.

## Adding Facebook to a Mac that's already locked

Version 1.3.0 hides Facebook's feed in Firefox. To also block facebook.com in Safari and Chrome, so the feed can't be opened there instead, the profile is installed again. Your friend types the admin password twice.

1. Back up the current folder first: copy everything except `previous-builds` into `previous-builds/nsfw-blocker-<YYYY-MM-DD-HHMM>` inside the blocker's folder.
2. Replace `extension/`, `lockdown/lockdown.sh`, `extension-upload.zip` and `README.md` in the blocker's folder with the new ones.
3. Sign 1.3.0 and install it as in "Updating a locked Mac" below.
4. Run `sudo bash lockdown.sh` in the `lockdown` folder, give the same answers as last time, and type the admin password. From 1.4.0 it no longer asks about Instagram or Facebook: they're always blocked outside Firefox.
5. In **System Settings > General > Device Management**, click **NSFW Blocker** and **Install**, and your friend enters the admin password.
6. Quit Safari, Chrome and Firefox with Cmd+Q and open them again. In Firefox, facebook.com should show "The feed is turned off", and facebook.com/messages should open. In Safari, facebook.com should show "You cannot browse this page".

## Adding the Tor block to a Mac that's already locked

The add-on doesn't change, so there's nothing to sign.

1. Back up the current folder first: copy everything except `previous-builds` into `previous-builds/nsfw-blocker-<YYYY-MM-DD-HHMM>` inside the blocker's folder.
2. Replace the `lockdown` folder and `README.md` in the blocker's folder with the new ones.
3. Run `sudo bash lockdown.sh` in the `lockdown` folder, give the same answers as last time, and type the admin password. It should say "Tor Guard is on".
4. In **System Settings > General > Device Management**, click **NSFW Blocker** and **Install**, and enter the admin password.
5. Quit your browsers with Cmd+Q and open them again. torproject.org should be blocked in each. If Tor Browser is installed, opening it should close it again within a few seconds.

## Adding the removal password to a Mac that's already locked

The add-on doesn't change, so there's nothing to sign.

1. Back up the current folder first: copy everything except `previous-builds` into `previous-builds/nsfw-blocker-<YYYY-MM-DD-HHMM>` inside the blocker's folder.
2. Replace the `lockdown` folder and `README.md` with the new ones, and add `Get the removal password.command`.
3. Run `sudo bash lockdown.sh` in the `lockdown` folder, give the same answers as last time, and pick words or hours.
4. In **System Settings > General > Device Management**, double-click **NSFW Blocker** and **Install**. The Terminal window should then say **Installed**.
5. To check it, click **NSFW Blocker**, then the minus button. It should ask for a removal password. Type a wrong one: the profile should stay.

## Getting the removal password

Double-click **Get the removal password.command**. If you picked words, it shows them one at a time and gives you the password at the end. If you picked hours, it starts the wait; open it again when the wait is over. During the wait, typing `keep` cancels it.

Once you've seen the password, it no longer protects much, so run `sudo bash lockdown.sh` again to lock with a new one. That's also when you can pick a different number of words or hours. Until you've seen it, running `lockdown.sh` keeps the password and what it costs, so an update can't make the lock weaker.

A few things to know:

- `lockdown.sh` takes the locked profile off and opens the new one, because a profile without the password can't take its place. Nothing is blocked between those two moments, so install the new one right away.
- The password is in `/Library/Application Support/nsfw-blocker/private`, which only an administrator can read. It isn't written to any log, and the profile file, which also holds it, moves there after installing.
- Changing the Mac's clock would shorten a wait.

## After the rename to NSFW Blocker (1.4.2)

The add-on, the lock profile and their files are now called NSFW Blocker / `nsfw-blocker`. The locked add-on now lives in `/Library/Application Support/nsfw-blocker`, so run `sudo bash lockdown.sh` once and install the profile, as in "Adding Facebook" step 4 and 5. Until then `update.sh` says the lock still uses its old name. The new profile replaces the old one, because its hidden identifier didn't change. The add-on's ID (`reddit-nsfw-blocker@self-hosted`) didn't change either, so Firefox and addons.mozilla.org treat it as the same add-on.

## Updating a locked Mac

1. Sign the new version. On your add-on's page at addons.mozilla.org, click **Upload New Version**, choose **On your own**, and upload the new `extension-upload.zip`.
2. Download the signed `.xpi` and put it next to this README. Any name works: `update.sh` picks the signed `.xpi` with the highest version.
3. Run `sudo bash update.sh` from the `lockdown` folder. This needs the admin password.
4. Quit Firefox with Cmd+Q and open it again. Firefox picks up the newer version from the locked folder.

## Undo (for the admin)

On the Mac, first get the removal password (see above), and only delete the folders below after the profile is gone, because the password is in one of them. Go to System Settings > General > Device Management, remove **NSFW Blocker**, and enter the admin password and the removal password. To stop Tor Guard, run `sudo launchctl bootout system/local.torguard` and delete `/Library/LaunchDaemons/local.torguard.plist` and `/Library/Application Support/Tor Guard`. Then delete `/Library/Application Support/nsfw-blocker` and, from before the rename, `/Library/Application Support/RedditNSFWBlocker`, if they exist. On Android, reverse the settings above.
