# Feed Guard

A small Android app that makes the NSFW Blocker add-on pointless to switch off on the phone.

Firefox for Android has no way to lock an add-on: anyone can turn it off in a few taps. Feed Guard closes that gap. **Instagram and Reddit only open in Firefox while the add-on is running on the page.** Turn the add-on off, remove it, or open those sites in a private tab where it isn't allowed, and Feed Guard covers the page within a few seconds.

It's built to sit next to OwnDroid and the "Tighter Android lock" setup, where OwnDroid's lock holds the only key.

Since 0.2.0 it can also turn the phone into a dumbphone: **the screen stays black and white** (maps come back in colour by themselves), **only the apps on your list open**, and **switching Feed Guard off doesn't stick**. All of it runs on stock Android, without unlocking the bootloader.

Since 0.3.0 bank apps such as Nubank open on the locked phone too: Feed Guard switches itself and Watch Limit off for 10 minutes while one opens, with Firefox and YouTube paused meanwhile (see Banking mode).

Since 0.4.0 **news and YouTube ReVanced are off for the first 2.5 hours of the day**: after the phone has been left alone overnight, the first unlock in the morning covers news sites in Firefox and pauses news apps and YouTube ReVanced for 2.5 hours (see Morning news block).

## What it does

- **Covers Instagram and Reddit in Firefox without the add-on.** The add-on (version 1.2.0 or newer) puts an invisible marker on every Instagram and Reddit page, with a timestamp it refreshes every 2 seconds. The marker only shows while the add-on's stylesheet is applied, and the timestamp only moves while its script runs. Feed Guard reads Firefox's address bar and looks for the marker through Android's accessibility service. Firefox removes both as soon as the add-on is turned off, so on an Instagram or Reddit page Feed Guard finds the marker gone or stale and covers the screen. The cover has two buttons: **Open a new tab** and **Go to the home screen**. Back works too.
- **Pauses other browsers and the Instagram and Reddit apps.** Any app that opens web links, apart from Firefox, is paused when it's installed. So are the Instagram and Reddit apps and the common third-party Reddit and Instagram apps. A paused app is greyed out and shows "blocked by your admin". This needs OwnDroid's "Change package state" delegation.
- **No more false covers (0.4.6).** 0.4.5 and earlier read the marker's time from Android's remembered copy of the page, which Firefox doesn't update when only a label changes. On a page where nothing moved for 12 seconds the time looked old, so the cover came and went every few seconds even with the add-on on. 0.4.6 asks Firefox for the marker's current label on every check.
- **Pauses Tor for good (0.4.5; Orbot and other Tor apps since 0.4.7).** Tor gets past NextDNS and every filter on the phone, so the Tor Project's apps (Tor Browser with its alpha and nightly builds, Orbot, and Tor VPN: every package starting with `org.torproject.`), InviZible Pro and the old Orfox are paused even if they're on the allowlist, and paused again within a second if someone lifts the pause in OwnDroid. It goes by package name, so a Tor app published under another name isn't recognised, and neither is the `tor` program inside Termux.
- **Pauses Firefox if Feed Guard itself is switched off** and can't switch itself back on (see below). Firefox stays paused until the access is back on. A check every 15 minutes, and one after each restart, catch the case where the switch-off happened while Feed Guard wasn't running.
- **Only starts covering pages once it has seen the add-on.** Until it first sees the marker, it covers nothing. You can install it before the add-on update reaches the phone.

It never lifts a pause it didn't make, so it can't undo a pause set in OwnDroid or by Watch Limit. If an app paused for being a browser is unpaused in OwnDroid, Feed Guard leaves that app alone until it's uninstalled and installed again. It spots a reinstall even if it happened while Feed Guard was off, during banking mode for example.

### Dumbphone locks (0.2.0)

These need the **secure settings permission** (`WRITE_SECURE_SETTINGS`), which only adb can give. Feed Guard uses it for two settings and nothing else: colour correction, and the list of switched-on accessibility services, where it touches only its own entry and, for banking mode (0.3.0), Watch Limit's.

- **Black and white.** Feed Guard sets Android's colour correction to Grayscale and puts it back within a moment if anything changes it: the Quick Settings tile, the accessibility shortcut, Settings. Colour comes back only while nothing but a colour app is on screen, by default Google Maps, CoMaps or Organic Maps. Pull down the shade, lock the phone or switch to any other app, and it's black and white again. When in doubt it chooses black and white. On by default once the permission is there.
- **The keyboard doesn't switch anything (0.4.8).** Each switch between colour and black and white makes Android close and reopen the keyboard. 0.4.7 and earlier went black and white when the keyboard opened, so in a map's search box the switch closed the keyboard, the map without it got its colour back, that closed the keyboard again, and so on, up to 30 times in 22 seconds. Now the screen stays as it is while the keyboard is open in a colour app: in colour if the map was, black and white if the keyboard was there first. If something else makes colour come and go three times in a row, within 2 seconds each time, colour waits 10 seconds before the next try.
- **Allowlist mode ("only apps on your list").** Off by default, which is blocklist mode: any app runs except other browsers, the Instagram and Reddit apps and the blocklist (`blocked_apps`). Turned on, it pauses every app with an icon in the app drawer and every app you installed yourself, unless it's on your list. The phone's basics are never paused: calls, texts, contacts, the clock, the keyboard, the file picker, settings, emergency info, OwnDroid and Watch Limit. Unlike the browser rule, this one keeps re-pausing: an app unpaused in OwnDroid, or by Watch Limit, is paused again within a second. A newly installed app is paused as soon as it's installed, so sideloading something doesn't get it past the list.
- **The list is pinned to signatures.** For each listed app you installed yourself, Feed Guard remembers the certificate it was signed with. If that app is later replaced by one with the same name but a different signer, such as a browser repackaged as `com.whatsapp`, it doesn't count as listed. To accept a new copy, take it off the list, save, and put it back.
- **Switching it off doesn't stick.** If its accessibility access is switched off, Feed Guard switches it straight back on, and checks again a few seconds later and every 15 minutes. Without the permission it falls back to the old dead-man switch and pauses Firefox.
- **It points out holes.** The status screen lists apps Android won't let it pause, listed apps that aren't the copy that was listed, and any other app holding the secure settings permission, since that permission can switch Private DNS off.

### Banking mode (0.3.0)

Bank apps such as Nubank refuse to open while an accessibility service installed from outside the Play Store is switched on, because remote-access scams ("golpe da mão fantasma") use one to empty accounts. Feed Guard and Watch Limit are such services. So while a bank app opens, Feed Guard switches both off for a short while. It needs the secure settings permission.

- **Open the bank app with the "Open bank app" icon.** It switches Feed Guard and Watch Limit off, waits until Android no longer lists them as switched on, and only then opens the bank app, so the bank's check at start-up finds them off. Opening the bank app the usual way works too, but Feed Guard only notices it once it's on screen, which can be after the bank has checked. If the bank app then shows its warning, close it and open it again.
- **They stay off for 10 minutes** from the last time a bank app opened, then switch back on by themselves. Opening a bank app again starts the 10 minutes again. A notification shows the time left and has a **Turn back on now** button, and so does Feed Guard's status screen. A restart, or switching Feed Guard back on in Accessibility settings, ends banking mode too.
- **Nothing they guard opens meanwhile.** Before it switches itself off, Feed Guard pauses Firefox, and Watch Limit pauses the YouTube apps as soon as it's off. Both open again once the guards are back on. Apps installed meanwhile, or uninstalled and installed again, are caught by a check every 20 seconds. The screen stays black and white, without the colour exception for maps.
- **Nothing is hidden from the bank.** Banking mode really switches the guards off, so the bank's check sees the phone as it is.
- **Which apps are bank apps** is set in OwnDroid (**Bank apps**, below; Nubank unless set). Firefox, the Instagram and Reddit apps, other browsers, the Play Store, OwnDroid, Watch Limit and the phone's basics never count, so listing one can't switch the guards off.

Feed Guard can't tell when the bank app closes: the part of it that watches the screen is the part that's switched off. That's why banking mode lasts a fixed time.

### Morning news block (0.4.0)

- **What starts it.** The phone was left alone for **6 hours or more**, and you unlock it **between 6 AM and noon**. "Left alone" means the screen stayed off, or lit up only for a notification without being unlocked. The stretch runs from the last time the screen went off after an unlock (or the phone shut down) to the next unlock. An afternoon away from the phone doesn't count, because of the morning window.
- **What it blocks, for 2.5 hours (150 minutes).** News sites in Firefox get a cover saying when they open again, add-on or not. News apps and YouTube ReVanced are paused, even apps on your list, and unpaused when the time is up. Other browsers are paused anyway. The status screen shows when the block ends and which news apps it found.
- **The sites.** Brazil: globo.com (g1, O Globo, Valor, GE, and also Globoplay), uol.com.br (with Folha, and also UOL Mail), folha.com.br, estadao.com.br, cnnbrasil.com.br, r7.com, terra.com.br, metropoles.com, poder360.com.br, veja.abril.com.br, exame.com, cartacapital.com.br, gazetadopovo.com.br, infomoney.com.br, band.com.br, sbtnews.sbt.com.br, jovempan.com.br, correiobraziliense.com.br, istoe.com.br. International: bbc.com, bbc.co.uk, news.google.com, cnn.com, nytimes.com, theguardian.com, reuters.com, apnews.com, washingtonpost.com, aljazeera.com, bloomberg.com, foxnews.com, nbcnews.com, economist.com, elpais.com, lemonde.fr, news.yahoo.com, msn.com. Each covers its subdomains.
- **The apps.** Google News, g1, CNN, AP News, BBC News, The New York Times, The Guardian, The Washington Post, Fox News, NBC News, Bloomberg and Microsoft Start, and YouTube ReVanced (with ReVanced Extended and Vanced), plus any app that calls itself a news app (Android's "news" app category).
- **It can't be cut short.** The time is counted while the phone is on, not by the clock, so changing the clock doesn't end it, and a restart doesn't either: the count carries on afterwards. Time with the phone switched off doesn't count. Changing the settings, or turning it off, happens in OwnDroid, behind its lock. Banking mode during the block pauses Firefox anyway, and the news apps stay paused.
- **What it keeps.** When the phone was last put down, whether a block runs, and the last unlock with what it led to. Nothing else, and nothing leaves the phone.
- **Why it didn't start.** The status screen's morning block line ends with the last unlock it saw and what came of it, for example "after 3 h 55 min untouched: too short to count as a night". 0.4.0 to 0.4.4 never saw an unlock at all: Android doesn't hand the unlock broadcast, which comes from System UI, to a receiver that isn't exported. 0.4.5 registers it exported (the screen broadcasts are protected, so no app can fake them), and also notices an unlock from what's on screen in case the broadcast is missed.

## What it reads

Firefox's windows: the address bar and the page's accessibility tree. That's the same information a screen reader gets. For every other window it reads only which app it belongs to, to know when a map is the only thing on screen. It stores the last time it saw the add-on and the address bar, the list of apps it paused and when they were installed, and the signature fingerprints of listed apps. Nothing leaves the phone, and the app has no internet permission.

The status screen shows what it last saw in Firefox: the page's host (never the full address), whether the marker was there, and whether the page was covered. If something doesn't work, a screenshot of that screen is the quickest way to find out why.

## Setup

Do this during the OwnDroid setup in the "Tighter Android lock" guide. **Install it after that guide's Step 2 and before its Step 3**: Step 2 takes the secure settings permission away from every app, and Step 3 turns off USB debugging. **Do the OwnDroid part before Step 4**, which locks OwnDroid.

1. **Install it from your Mac**, while USB debugging is still on, and give it the secure settings permission:
   ```
   adb install -r FeedGuard-0.4.8.apk
   adb shell pm grant io.github.zinzuzu.feedguard android.permission.WRITE_SECURE_SETTINGS
   ```
   Installing over adb avoids Android's "restricted setting" block on accessibility for downloaded apps, and Google's sideloading checks. The screen turns black and white once step 2 below is done.

   **Update it over adb too, or with the phone kit.** Don't open a newer APK on the phone itself: Android 15 and newer then counts Feed Guard as a downloaded app and switches its accessibility access off.
2. **Turn it on.** Open Feed Guard, tap **Open accessibility settings**, choose **Feed Guard** and turn it on. Allow notifications when it asks.
3. **Settings › Apps › Feed Guard:** turn off **Pause app activity if unused**.
4. **In OwnDroid:**
   - Tap the shield icon › **Delegated admins** › add `io.github.zinzuzu.feedguard` with **Change package state**. Feed Guard pauses Chrome, Firefox Focus and any other browser straight away.
   - **Applications**: open Feed Guard and turn on **Block uninstall** and **Disable user control**. Do the same for **Firefox**, so it can't be uninstalled or have its data cleared, either of which would remove the add-on.
5. **Make Firefox your default browser** (Settings › Apps › Default apps › Browser), so links from other apps open in Firefox rather than in a paused browser.
6. **Arm it.** Once Firefox has add-on version 1.2.0 or newer, open instagram.com in Firefox. Feed Guard says "Feed Guard is on" and the status screen shows **Add-on check: Active**.
7. **Test it.** On instagram.com, turn the add-on off in Firefox's menu › Extensions. Within a few seconds the page is covered. Turn the add-on back on. Then turn Feed Guard off in Accessibility settings: it should switch itself back on within a second or two. Try the Color correction tile in Quick Settings: the screen stays black and white. Open Google Maps: it's in colour, and stays in colour while you type in its search box. Pull down the shade and it's black and white again.

### Settings, in OwnDroid

OwnDroid › Applications › Feed Guard › **Managed configuration**. A setting nobody has set uses its default.

| Setting | Key | Default | What it does |
|---|---|---|---|
| Allowlist: apps never paused | `allowed_apps` | empty | Package names, separated by commas. Never paused, browsers included; Feed Guard lifts its own pause on them. In allowlist mode, these are the only apps that open. |
| Allowlist mode (only listed apps open) | `only_listed_apps` | off | Off is blocklist mode: any app runs except other browsers, the Instagram and Reddit apps and the blocklist. On pauses every app that isn't on the allowlist, apart from the basics. |
| Black and white | `grayscale` | on | Keep the screen black and white (needs the secure settings permission). Turned off here, Feed Guard gives colour back once and leaves colour correction to you. |
| Apps shown in colour | `color_apps` | Google Maps, CoMaps, Organic Maps | Package names. Write `none` for no colour at all. |
| Blocklist: apps always paused | `blocked_apps` | empty | More package names, paused like browsers unless they're on the allowlist. |
| Morning news block | `news_block` | on | Turn news off for a while after the phone has been left alone overnight. |
| Hours left alone | `news_gap_hours` | 6 | Hours untouched that count as a night's sleep (1 to 23). |
| From hour, until hour | `news_from_hour`, `news_until_hour` | 6, 12 | The first unlock counts only from this hour and before that one (0 to 23). |
| Minutes | `news_minutes` | 150 | How long news stays off (at most 240). |
| News sites | `news_sites` | the list above | Web addresses, separated by commas. Subdomains included. Write `none` for no sites. |
| News apps | `news_apps` | the list above | Package names. Apps in Android's news category are paused too. |
| Bank apps (banking mode) | `bank_apps` | Nubank (`com.nu.production`) | Package names. While one of these opens, Feed Guard and Watch Limit switch off for 10 minutes (see Banking mode). Write `none` to turn banking mode off. |

### Turning on allowlist mode

1. **Install everything you want to keep first**, while it can still open: banking, authenticator, maps, messengers. An app installed after the list is on gets paused on arrival, and its signature is pinned the moment it's added to the list.
2. **Build the list.** Open Feed Guard › **Pick apps for your allowlist**, tick the apps and tap **Copy**. It copies their package names; it doesn't change anything by itself. Don't forget your authenticator, banking apps, a file manager (to open APKs you sideload) and the camera if you want one. The basics never need listing.
3. **In OwnDroid's managed configuration for Feed Guard**, paste into **Allowlist: apps never paused**, turn on **Allowlist mode**, and save. Feed Guard pauses everything else within a second and lists it on its status screen, with package names, in case something you need is missing.
4. **The Play Store can't be paused.** Android keeps it unpausable because it checks app installs. If you don't want it, hide it in OwnDroid › Applications. You then update your apps by sideloading. If you keep it, anything installed from it is paused on arrival, and your listed apps keep getting updates.
5. **Lock the defaults.** Android won't let any app pause the default home screen or phone app, so a sideloaded app made the default would get past the list. If OwnDroid offers the restriction **Config default apps** (Android 14 and newer), turn it on once Firefox, your launcher and your phone app are set as defaults.

## What it doesn't cover

- **News the morning block doesn't see.** It covers news sites in Firefox and pauses news apps. It doesn't see news inside other apps: the Google app's Discover feed, YouTube, Telegram channels or in-app browsers.
- **Browsers built into other apps.** Telegram, Messenger and similar apps have their own in-app browsers. Feed Guard doesn't watch them. Instagram there means logging in again each time, which is slow, but possible. With "Only apps on the list" on, this only matters for listed apps, Telegram above all.
- **Apps Android won't let it pause:** the Play Store, the default home screen and phone app, and apps that are device admins. The status screen lists any it tried.
- **A split second of colour.** Leaving a map for another app can show that app in colour for a moment before the grey comes back.
- **Banking mode's 10 minutes.** While it's on, nothing watches the screen. Firefox and the YouTube apps are paused, but an app installed meanwhile, or uninstalled and installed again, can open until the next 20-second check pauses it.
- **OwnDroid's code and a factory reset.** Both undo everything, on purpose.
- **A future Firefox redesign.** If Firefox changes its address bar, Feed Guard warns you that it can't read it and falls back to page titles. That still catches the Instagram and Reddit home feeds, but not every page. It then needs an update.
- **Speed.** Any accessibility service makes Firefox turn on its accessibility support, which costs a little speed on heavy pages. Watch Limit does the same.

## Building

No Gradle needed. On Ubuntu:

```
sudo apt-get install aapt zipalign apksigner android-sdk-platform-23 openjdk-17-jdk-headless
bash fetch-tools.sh        # android.jar (Android 16) and Google's D8 dexer
bash test/run.sh           # off-phone tests
KEYSTORE=/path/feed-guard.p12 KS_PASS=... bash build.sh
```

The signing key isn't in this repo, and must never be. Android lets anyone holding it install an update over the locked app, and **Block uninstall** doesn't stop an update. Since 0.2.0 that matters more: an update would inherit the secure settings permission, which can switch Private DNS off, and sideloading is allowed on the dumbphone. Keep the key out of easy reach, for example sealed with the same time lock as OwnDroid's code. Today it lives in the project's shared files.

## How the pieces fit

| File | Job |
|---|---|
| `GuardService.java` | The accessibility service: checks Firefox, shows the cover, switches itself back on, dead-man switch, notices a bank app opening |
| `PageInspector.java` | Finds Firefox's address bar, loading bar and the add-on marker |
| `CoverDecision.java` | Decides when to cover: grace period, loading, memory, arming |
| `UrlText.java`, `MarkerText.java` | Read the address and the marker |
| `AppGate.java`, `AppRules.java`, `Pins.java` | Which apps to pause (browser rule, list rule, news rule, the basics), signature pins, and pausing through OwnDroid |
| `ColorGuard.java`, `ColorRules.java`, `ColorDecision.java` | Black and white, which screens may show colour, and when to switch |
| `NewsRules.java`, `NewsBlock.java` | Morning news block: its settings and site list, when an unlock is waking up, and counting its time across restarts |
| `SecureSettings.java`, `ServiceList.java` | The only two settings the secure settings permission is used for: colour correction and the switched-on accessibility services |
| `BankRules.java`, `BankMode.java` | Banking mode: which apps are bank apps, how long it lasts, and switching the guards off and back on in a safe order |
| `BankActivity.java`, `BankReceiver.java` | The "Open bank app" icon, and the notification's "Turn back on now" |
| `Config.java` | The settings from OwnDroid's managed configuration |
| `WatchdogJob.java`, `BootReceiver.java` | The 15-minute, after-restart and right-after-switch-off safety net, and banking mode's 20-second checks, and the check at the end of the news block |
| `MainActivity.java` | Status screen and the list picker, with no off switch (its banking-mode button only ends banking mode early) |
| `../extension/guard-marker.js`, `.css` | The marker, in the add-on |
