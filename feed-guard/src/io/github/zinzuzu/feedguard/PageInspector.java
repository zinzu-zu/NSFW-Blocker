package io.github.zinzuzu.feedguard;

import android.graphics.Rect;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.accessibility.AccessibilityWindowInfo;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.List;

/**
 * Looks at Firefox's windows through accessibility and reports four things:
 * the address in the address bar, whether a page is loading, whether the
 * add-on's marker is on the page, and whether add-on 1.1.x's feed panel is.
 *
 * Address bar ids, checked against Firefox's source in November 2026:
 * - "ADDRESSBAR_URL_BOX": the Compose toolbar's origin button. Its description
 *   is "{title} {url}. {hint}". Compose test tags show up as bare resource ids.
 * - "mozac_browser_toolbar_url_view": the older view-based toolbar.
 * The page itself is a GeckoView, which reports class android.webkit.WebView
 * and gives each element its DOM id as the resource id.
 */
final class PageInspector {
    private PageInspector() {}

    static final String WEBVIEW_CLASS = "android.webkit.WebView";
    static final String[] URL_IDS = {"ADDRESSBAR_URL", "ADDRESSBAR_URL_BOX", "mozac_browser_toolbar_url_view"};
    static final String[] PROGRESS_IDS = {"ADDRESSBAR_PROGRESSBAR", "mozac_browser_toolbar_progress"};
    /** Limits per check, so a huge page can't stall the guard. */
    static final int NATIVE_NODE_BUDGET = 1500;
    static final int WEB_NODE_BUDGET = 400;

    static final class Snapshot {
        boolean firefoxVisible;
        boolean urlBoxFound;
        String urlText;
        boolean loading;
        boolean webContent;
        String pageTitle;
        String markerLabel;
        /** Add-on 1.1.x's "feed is turned off" panel is on the page. */
        boolean feedPanel;
        int nodesVisited;
    }

    /**
     * @param windows the on-screen windows, from AccessibilityService.getWindows()
     * @param screenArea width x height of the screen, to skip picture-in-picture windows
     */
    static Snapshot inspect(List<AccessibilityWindowInfo> windows, long screenArea) {
        Snapshot s = new Snapshot();
        if (windows == null) return s;

        // Every Firefox window is searched (the page and the toolbar could sit in
        // different windows), but Firefox only counts as on screen if one of its
        // windows covers at least 30% of it. A picture-in-picture video alone doesn't.
        List<AccessibilityNodeInfo> roots = new ArrayList<>();
        Rect r = new Rect();
        for (AccessibilityWindowInfo w : windows) {
            if (w.getType() != AccessibilityWindowInfo.TYPE_APPLICATION) continue;
            AccessibilityNodeInfo root = w.getRoot();
            if (root == null || !Guard.FIREFOX.equals(str(root.getPackageName()))) continue;
            roots.add(root);
            w.getBoundsInScreen(r);
            if ((long) r.width() * r.height() * 10 >= screenArea * 3) s.firefoxVisible = true;
        }
        if (!s.firefoxVisible) return s;

        // Firefox's own interface, breadth-first. The page itself is set aside.
        List<AccessibilityNodeInfo> pages = new ArrayList<>();
        ArrayDeque<AccessibilityNodeInfo> queue = new ArrayDeque<>(roots);
        int budget = NATIVE_NODE_BUDGET;
        while (!queue.isEmpty() && budget-- > 0) {
            AccessibilityNodeInfo n = queue.poll();
            s.nodesVisited++;
            if (WEBVIEW_CLASS.equals(str(n.getClassName()))) {
                pages.add(n);
                continue;
            }
            String id = n.getViewIdResourceName();
            if (id != null) {
                if (!s.urlBoxFound && matches(id, URL_IDS) && !n.isEditable()) {
                    s.urlBoxFound = true;
                    String t = str(n.getText());
                    s.urlText = t.isEmpty() ? str(n.getContentDescription()) : t;
                } else if (matches(id, PROGRESS_IDS) && n.isVisibleToUser()) {
                    s.loading = true;
                }
            }
            addChildren(queue, n);
        }

        // The page: the marker is the first element of the document, so this is quick.
        for (AccessibilityNodeInfo page : pages) {
            s.webContent = true;
            if (s.pageTitle == null) {
                String title = str(page.getText());
                if (!title.isEmpty()) s.pageTitle = title;
            }
            if (s.markerLabel == null) s.markerLabel = findMarker(page, s);
        }
        return s;
    }

    private static String findMarker(AccessibilityNodeInfo page, Snapshot s) {
        ArrayDeque<AccessibilityNodeInfo> queue = new ArrayDeque<>();
        queue.add(page);
        int budget = WEB_NODE_BUDGET;
        while (!queue.isEmpty() && budget-- > 0) {
            AccessibilityNodeInfo n = queue.poll();
            s.nodesVisited++;
            String text = str(n.getText());
            String desc = str(n.getContentDescription());
            if (!s.feedPanel && MarkerText.looksLikeFeedPanel(n.getViewIdResourceName(), text, desc)) s.feedPanel = true;
            if (MarkerText.looksLikeMarker(text) || MarkerText.looksLikeMarker(desc)
                    || MarkerText.ELEMENT_ID.equals(n.getViewIdResourceName())) {
                return currentLabel(n);
            }
            addChildren(queue, n);
        }
        return null;
    }

    /**
     * The marker's label as the page has it now, not as Android remembers it.
     *
     * Android keeps a copy of every element Feed Guard has read and only forgets
     * it when the app reports a change. Firefox doesn't report a changed label
     * (only elements being added, moved or removed), so on a page where nothing
     * else moved for a while the remembered label kept its old time, looked stale
     * after 12 seconds, and the page was covered until something on it moved
     * again: the cover came and went every few seconds while the add-on was on.
     * refresh() asks Firefox again, past that copy. If the element is gone, the
     * marker is gone.
     */
    private static String currentLabel(AccessibilityNodeInfo n) {
        if (!n.refresh()) return null;
        String text = str(n.getText());
        String desc = str(n.getContentDescription());
        if (MarkerText.looksLikeMarker(text)) return text;
        if (MarkerText.looksLikeMarker(desc)) return desc;
        return text.isEmpty() ? desc : text;
    }

    private static void addChildren(ArrayDeque<AccessibilityNodeInfo> queue, AccessibilityNodeInfo n) {
        int count = n.getChildCount();
        for (int i = 0; i < count; i++) {
            AccessibilityNodeInfo child = n.getChild(i);
            if (child != null) queue.add(child);
        }
    }

    static boolean matches(String resourceId, String[] ids) {
        for (String id : ids) {
            if (resourceId.equals(id) || resourceId.endsWith(":id/" + id)) return true;
        }
        return false;
    }

    private static String str(CharSequence cs) {
        return cs == null ? "" : cs.toString();
    }
}
