package io.github.zinzuzu.feedguard;

/**
 * Decides, look by look, when to switch between black and white and colour.
 *
 * A switch has a side effect: Android changes the screen's colour mode with it
 * (ColorDisplayService), and the keyboard answers that by closing and opening
 * (InputMethodService.resetStateForNewConfiguration). Up to 0.4.7 an open
 * keyboard called for black and white. In a map's search box that went round
 * in circles: black and white made the keyboard close, a map without a
 * keyboard brought colour back, that made the keyboard close again, and so on.
 *
 * So an open keyboard doesn't cause a switch any more (ColorRules.KEEP). An app
 * can answer a switch by starting over too, so if colour comes and goes a few
 * times in a row, it rests in black and white instead of going on.
 *
 * Pure Java, so it can be tested off the phone.
 */
final class ColorDecision {
    /** Colour comes back only after the screen has shown just colour apps this long. */
    static final long SETTLE_MS = 300;
    /** While in colour, look again this often, in case a window change was missed. */
    static final long COLOUR_RECHECK_MS = 2000;
    /** Colour that had to go again within this time was a false start. */
    static final long FALSE_START_MS = 2000;
    /** From this many false starts in a row, colour rests REST_MS before the next try. */
    static final int MAX_FALSE_STARTS = 3;
    static final long REST_MS = 10_000;
    /** No need to look again before the next window change. */
    static final long NO_RECHECK = -1;

    private boolean colour;
    private long colourAt;
    private long settlingSince = -1;
    private int falseStarts;
    private long restUntil;

    /** What the screen should show now. Starts in black and white. */
    boolean colour() {
        return colour;
    }

    /**
     * @param look what's on screen, from ColorRules.look
     * @param now ms on a clock that never jumps
     * @return look again after this many ms, or NO_RECHECK
     */
    long decide(int look, long now) {
        if (look != ColorRules.COLOUR) settlingSince = -1;
        if (look == ColorRules.GRAY) {
            if (colour) {
                falseStarts = now - colourAt < FALSE_START_MS ? falseStarts + 1 : 0;
                if (falseStarts >= MAX_FALSE_STARTS) restUntil = now + REST_MS;
            }
            colour = false;
        } else if (look == ColorRules.COLOUR && !colour) {
            if (settlingSince < 0) settlingSince = now;
            long wait = Math.max(settlingSince + SETTLE_MS, restUntil) - now;
            if (wait > 0) return wait;
            colour = true;
            colourAt = now;
        }
        return colour ? COLOUR_RECHECK_MS : NO_RECHECK;
    }
}
