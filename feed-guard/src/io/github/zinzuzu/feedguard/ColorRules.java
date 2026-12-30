package io.github.zinzuzu.feedguard;

import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * When the screen may show colour: only while nothing but colour apps (maps)
 * are on screen. Any other app, the notification shade or the lock screen turns
 * it black and white again. The keyboard changes nothing, because a switch would
 * close it (see ColorDecision). When in doubt, black and white.
 *
 * Pure Java, so it can be tested off the phone.
 */
final class ColorRules {
    private ColorRules() {}

    /** Window kinds, mapped from AccessibilityWindowInfo's types by ColorGuard. */
    static final int IGNORED = 0;   // accessibility overlays (Feed Guard's own cover), split-screen divider, magnifier
    static final int APP = 1;       // an app's window, picture-in-picture included
    static final int KEYBOARD = 2;
    static final int SYSTEM = 3;    // status bar, navigation bar, shade, lock screen, volume panel, apps drawing over others

    /** What the screen calls for: black and white, colour, or whichever of the two it shows now. */
    static final int GRAY = 0;
    static final int COLOUR = 1;
    static final int KEEP = 2;

    /** Google Maps, CoMaps (Play and F-Droid builds) and Organic Maps. */
    static final Set<String> DEFAULT_COLOUR_APPS = AppRules.set(
            "com.google.android.apps.maps",
            "app.comaps.google",
            "app.comaps.fdroid",
            "app.organicmaps");

    static final class Win {
        final int kind;
        /** The app, for APP windows; null if it couldn't be read. */
        final String pkg;
        /** Width x height in pixels. */
        final long area;

        Win(int kind, String pkg, long area) {
            this.kind = kind;
            this.pkg = pkg;
            this.area = area;
        }
    }

    /**
     * @param windows what's on screen; null if it couldn't be read
     * @param screenArea width x height of the screen in pixels
     * @param colourApps packages allowed to show colour
     * @param keyboardPkg the keyboard in use, whose own pop-ups (accents, say) come as APP windows; null if unknown
     * @return GRAY, COLOUR or KEEP
     */
    static int look(List<Win> windows, long screenArea, Set<String> colourApps, String keyboardPkg) {
        if (windows == null || colourApps == null || colourApps.isEmpty() || screenArea <= 0) return GRAY;
        boolean colourApp = false;
        boolean keyboard = false;
        for (Win w : windows) {
            if (w == null) continue;
            switch (w.kind) {
                case APP:
                    if (w.pkg == null) return GRAY;
                    if (colourApps.contains(w.pkg)) colourApp = true;
                    else if (w.pkg.equals(keyboardPkg)) keyboard = true;
                    else return GRAY;
                    break;
                case KEYBOARD:
                    keyboard = true;
                    break;
                case SYSTEM:
                    // The status and navigation bars are thin strips. The shade, the lock
                    // screen and big overlays cover at least half the screen.
                    if (w.area * 2 >= screenArea) return GRAY;
                    break;
                default:
                    break;
            }
        }
        if (keyboard) return KEEP;
        return colourApp ? COLOUR : GRAY;
    }

    /**
     * The colour apps set in Feed Guard's managed configuration.
     *
     * @param value color_apps, or null if your friend never set it
     */
    static Set<String> colourApps(String value) {
        if (value == null) return DEFAULT_COLOUR_APPS;
        String v = value.trim();
        if (v.isEmpty() || v.toLowerCase(Locale.ROOT).equals("none")) return Collections.emptySet();
        return AppRules.parseList(v);
    }
}
