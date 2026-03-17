(() => {
    const initFlag = "__youtubeZenShortsFilterInitialized";

    if (window[initFlag]) {
        return;
    }

    window[initFlag] = true;

    const storageKey = "shortsFilterEnabled";
    const hiddenAttribute = "data-youtube-zen-hidden";
    const hiddenStyleId = "youtube-zen-hidden-style";
    const shortsShelfSelector = "ytd-rich-shelf-renderer[is-shorts]";
    const shortsSectionSelector = "ytd-rich-section-renderer";
    const watchSidebarSelector = "#secondary.style-scope.ytd-watch-flexy";
    const watchRelatedSelector = "#related.style-scope.ytd-watch-flexy";
    const guideShortsSelector = "a#endpoint.yt-simple-endpoint.style-scope.ytd-guide-entry-renderer[title='Shorts']";
    const guideEntrySelector = "ytd-guide-entry-renderer";
    const miniGuideShortsSelector = "a#endpoint.yt-simple-endpoint.style-scope.ytd-mini-guide-entry-renderer[href='/shorts/'][title='Shorts']";
    const miniGuideEntrySelector = "ytd-mini-guide-entry-renderer";

    let isEnabled = true;
    let observer = null;

    const filters = [
        {
            selector: shortsShelfSelector,
            getTarget(element) {
                return element.closest(shortsSectionSelector) ?? element;
            }
        },
        {
            selector: watchSidebarSelector,
            getTarget(element) {
                return getWatchPageTarget(element);
            }
        },
        {
            selector: watchRelatedSelector,
            getTarget(element) {
                return getWatchPageTarget(element);
            }
        },
        {
            selector: guideShortsSelector,
            getTarget(element) {
                return element.closest(guideEntrySelector) ?? element;
            }
        },
        {
            selector: miniGuideShortsSelector,
            getTarget(element) {
                return element.closest(miniGuideEntrySelector) ?? element;
            }
        }
    ];

    function isElement(node) {
        return node instanceof Element;
    }

    function getWatchPageTarget(element) {
        return window.location.pathname === "/watch" ? element : null;
    }

    function ensureHiddenStyle() {
        if (document.getElementById(hiddenStyleId)) {
            return;
        }

        const parent = document.head ?? document.documentElement;

        if (!parent) {
            return;
        }

        const style = document.createElement("style");
        style.id = hiddenStyleId;
        style.textContent = `[${hiddenAttribute}] { display: none !important; }`;
        parent.append(style);
    }

    function hideElement(element) {
        if (!element) {
            return;
        }

        element.setAttribute(hiddenAttribute, "true");
    }

    function restoreAllHiddenElements() {
        document.querySelectorAll(`[${hiddenAttribute}]`).forEach((element) => {
            element.removeAttribute(hiddenAttribute);
        });
    }

    function hideMatchingElements(node, filter) {
        if (!isElement(node)) {
            return;
        }

        if (node.matches(filter.selector)) {
            hideElement(filter.getTarget(node));
        }

        node.querySelectorAll(filter.selector).forEach((element) => {
            hideElement(filter.getTarget(element));
        });
    }

    function hideMatchesInNode(node) {
        if (!isEnabled || !isElement(node)) {
            return;
        }

        filters.forEach((filter) => {
            hideMatchingElements(node, filter);
        });
    }

    function hideMatchesInDocument() {
        if (!isEnabled) {
            return;
        }

        filters.forEach((filter) => {
            document.querySelectorAll(filter.selector).forEach((element) => {
                hideElement(filter.getTarget(element));
            });
        });
    }

    function startObserver() {
        if (observer || !document.body) {
            return;
        }

        observer = new MutationObserver((mutations) => {
            for (const mutation of mutations) {
                for (const node of mutation.addedNodes) {
                    hideMatchesInNode(node);
                }
            }
        });

        observer.observe(document.body, {
            childList: true,
            subtree: true
        });
    }

    function stopObserver() {
        if (!observer) {
            return;
        }

        observer.disconnect();
        observer = null;
    }

    function applyState(nextEnabled) {
        isEnabled = nextEnabled;

        if (!isEnabled) {
            stopObserver();
            restoreAllHiddenElements();
            return;
        }

        ensureHiddenStyle();
        restoreAllHiddenElements();
        hideMatchesInDocument();
        startObserver();
    }

    async function readEnabledState() {
        const stored = await browser.storage.local.get(storageKey);
        return stored[storageKey] ?? true;
    }

    async function syncStateFromStorage() {
        applyState(await readEnabledState());
    }

    function handleYoutubeNavigation() {
        if (!isEnabled) {
            restoreAllHiddenElements();
            return;
        }

        restoreAllHiddenElements();
        hideMatchesInDocument();
        startObserver();
    }

    browser.storage.onChanged.addListener((changes, areaName) => {
        if (areaName !== "local" || !(storageKey in changes)) {
            return;
        }

        applyState(changes[storageKey].newValue ?? true);
    });

    document.addEventListener("yt-navigate-finish", handleYoutubeNavigation, true);

    if (document.readyState === "loading") {
        document.addEventListener("DOMContentLoaded", syncStateFromStorage, { once: true });
    } else {
        syncStateFromStorage();
    }
})();
