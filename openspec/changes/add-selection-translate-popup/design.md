# Design

## Context

See `proposal.md` for motivation and scope, and the specs `selection-translation` and `translation-provider` for the required behaviour.

The repository has no extension code yet; this change creates it from scratch. Constraints that shape the approach:

- Manifest V3 on desktop Chrome and Edge. The background script is a service worker that the browser may stop when idle, so it cannot hold timers or state that must survive.
- Content scripts in different tabs cannot talk to each other directly. Every message between the web page and the Google Translate page goes through the service worker.
- The Google Translate page has no public contract. Measurements were taken on `translate.google.com.vn` during exploration; the extension uses `translate.google.com`, so they are re-checked there first:
  - the page has one source `<textarea>`; with `hl=en` its `aria-label` is `Source text`;
  - the translation is a `span` whose `lang` attribute is the target language (for example `span[lang="vi"]`);
  - setting the textarea value and dispatching an `input` event translates without reloading the page, and the page updates the `text=` URL parameter itself;
  - the page waits about 320 ms before sending its translation request, whatever event is dispatched (`input`, `Enter`, `change`); the request takes about 330-450 ms; the result is drawn about 20 ms after the response; end to end about 0.65-0.8 s;
  - after new text is typed, the previous result stays visible for about 300 ms; typing the same text again changes nothing in the result area;
  - clearing the textarea empties the result area within about 35-50 ms;
  - in 6 of 6 runs the result text did not change after it first appeared.

## Goals / Non-Goals

**Goals:**

- One clear message path: web page content script -> service worker -> Google Translate content script, and back.
- A translation method behind one interface, so another method can be added in the service worker without touching the page code.
- Source and target languages passed as parameters everywhere, with `auto` -> `vi` as the only defaults, so other target languages can be added later.
- A popup that the host page's CSS cannot affect.
- Logic that can be unit-tested without a browser: popup layout, newest-request-wins, timeout, tab choice, and the Google Translate page interaction against an HTML fixture.

**Non-Goals:**

- Automatic recovery of a broken Google Translate tab (injecting scripts into tabs opened before install, reloading discarded or frozen tabs, reloading the tab on Retry). Failures surface as an error with Retry.
- Preventing the browser from discarding the Google Translate tab.
- A separate time limit inside the Google Translate tab; the 10-second limit on the web page is the only one.
- Falling back to loading the translation through the URL when the page is slow.
- Caching translations.
- Reading Google's network responses to detect the result.
- Opening or preparing the Google Translate tab before the first shortcut press.
- Translating while the user selects text, before the shortcut.
- Selections inside iframes.
- End-to-end browser tests.

## Decisions

### 1. Components and message flow

Three parts, each with one job:

```text
 web page tab                    service worker                     Google Translate tab
 (content/page)                  (background)                       (content/google-translate)
   |                                |                                   |
   |<-- {type:"shortcut"} ----------| chrome.commands.onCommand         |
   | read selection; empty -> stop  |                                   |
   | show "Translating...", id = n  |                                   |
   | start 10 s timer               |                                   |
   |-- {type:"translate", id, text, source, target} -->|                |
   |                                | provider.translate(...)           |
   |                                |  find / open / prepare the tab    |
   |                                |-- {type:"gt-translate", id, text, target} -->|
   |                                |                                   | clear, type, wait for text
   |                                |<-- {id, ok, text} / {id, ok:false, error} ---|
   |<-- {id, ok, text} / {id, ok:false, error} --------|                |
   | id != n or timed out -> ignore |                                   |
   | else show translation or error |                                   |
```

- The shortcut is a manifest `commands` entry with default `Alt+Shift+T`, which the browser lets the user change. The service worker forwards it to the active tab; the page content script reads the selection, because only the page can see it and measure its position.
- The page content script runs only in the top frame (`all_frames: false`). On pages where content scripts cannot run (browser pages, the extension store, the PDF viewer), the shortcut does nothing.

Alternatives considered: reading the selection in the service worker with `scripting.executeScript` (needs an extra permission and still needs the page script for the popup); running in all frames (out of scope for now).

### 2. One-time messages with a response

Every hop uses one-time messages: `chrome.runtime.sendMessage` from the page, `chrome.tabs.sendMessage` from the service worker, each answered through `sendResponse`. Each translation is one question and one answer, so the answer is tied to its question without managing connections. If the receiving tab closes or reloads before answering, the call fails, which the sender reports as a failure.

Alternatives considered: a long-lived `runtime.connect` port (needed only for streaming several messages or watching disconnects, and must be reopened whenever the service worker is stopped or the tab reloads); `chrome.storage` change events (slower and has no notion of which request an answer belongs to); `BroadcastChannel` / `postMessage` (do not work across origins).

### 3. Newest request wins, timer on the web page

- The page content script gives each request an increasing `id` and remembers the current one. A response whose `id` is not current, or that arrives after the current request timed out, is ignored.
- The 10-second timer starts when the shortcut is pressed and runs in the page content script, which lives as long as the popup is shown. The service worker may be stopped at any time, so it holds no timer. The timer is internal only: the popup shows no countdown, just `Translating...` until the translation, an error or the timeout.
- `Retry` sends a new request, with a new `id`, for the same text.
- The Google Translate tab handles one request at a time, because the page has one input box. When a new request arrives, it stops waiting for the previous one and answers it with `superseded`.

### 4. Typing into the kept Google Translate page

The Google Translate content script translates by editing the open page instead of loading a new URL each time:

1. Clear the textarea and dispatch `input`; wait until the result `span` is empty.
2. Set the textarea to the text and dispatch `input`.
3. Watch the result area with a `MutationObserver`; the translation is done as soon as the result `span[lang=<target>]` first has text. No settling delay is added.

Clearing first is what makes the result unambiguous: an empty result area can only fill with the new translation, so the previous result (still visible for about 300 ms) is never read by mistake, and translating the same text twice still produces a change to observe. The observer is not slowed by timer throttling in background tabs.

All selectors (`textarea[aria-label="Source text"]`, the result `span[lang=...]`) live in one module, so a change to Google's page is fixed in one place. If the textarea or result area cannot be found, the answer is `page-unavailable`.

Alternatives considered: loading `...&text=<text>` for every translation (simpler to match results to requests, but reloads the page each time, about 1-2 s); treating the result as done only after it stops changing for a short time (measurements showed it never changes after first appearing, so the delay only adds latency); detecting completion from the page's network response (saves about 20 ms, but needs code injected into the page's own context and parsing Google's undocumented `batchexecute` format).

### 5. Choosing and preparing the Google Translate tab

The service worker, before each translation:

1. Queries open tabs on `https://translate.google.com/*`, including tabs the user opened. Tabs on other Google Translate domains, such as `translate.google.com.vn`, are not counted.
2. Picks the first one: windows in the order they were opened (lowest `windowId` first), and within a window the leftmost tab (lowest `index`). The choice is stable and does not depend on which window is focused.
3. If there is none, opens `https://translate.google.com/?hl=en&sl=<source>&tl=<target>&op=translate` with `active: false`, and waits for the tab to finish loading.
4. If the chosen tab's URL does not match that state (`hl`, `sl`, `tl`, `op`; the `text` parameter is ignored), navigates it to that URL once and waits for it to finish loading. Forcing `hl=en` keeps the page's labels, and so the selectors, the same for every user.
5. Sends the `gt-translate` message.

Later translations with the same languages find the tab already in the right state and skip the navigation. A different target language is just another state, handled by the same step 4.

Alternatives considered: the focused window first (the tab used would change as the user switches windows); only tabs the extension opened (the spec includes tabs the user opened); also counting tabs on `translate.google.com.vn` or other country domains of Google Translate (more domains in the manifest and the content script for no gain; the browser has no wildcard for the last part of a domain, so every country domain would be about 190 entries).

### 6. Replaceable translation method

```ts
interface TranslationProvider {
  translate(req: { text: string; source: string; target: string }): Promise<TranslateResult>;
}

enum TranslateError {
  PageUnavailable = "page-unavailable",
  Superseded = "superseded",
  NoResult = "no-result",
}

type TranslateResult =
  | { ok: true; text: string }
  | { ok: false; error: TranslateError };
```

- `TranslateError.PageUnavailable`: the translation page could not be opened or used (tab could not be created or reached, the page did not load, its elements were not found).
- `TranslateError.Superseded`: a newer request replaced this one; the page never shows it.
- `TranslateError.NoResult`: the page was reached but returned no translation.

Error codes are not written as raw strings anywhere: the `TranslateError` string enum is defined once in shared code, and every part sends, compares and maps errors through it. The string values keep messages between the parts readable.

The service worker holds the providers; the only one in this change is the Google Translate page provider (decisions 4 and 5). The page content script only sees `TranslateResult` and does not know which provider produced it, so adding an endpoint or API provider later does not change the popup. The 10-second timeout is decided by the page content script, so it is not a provider error.

The popup turns results into short English text through one map, kept in the same shared module, from each `TranslateError` (and the page's own timeout reason) to its message, for example `Could not open the translation page.`, `No translation was returned.` and, for the timeout, `Translation timed out.`.

Languages: `source` defaults to `auto` and `target` to `vi`, defined in one shared module together with a map from a target language to the `lang` attribute the result `span` uses, because for some languages that attribute may differ from the URL code.

### 7. Popup rendering

- A host element appended to the document with a `closed` Shadow DOM, so the page's CSS does not reach the popup and the popup's CSS does not leak into the page.
- Positioned with `position: absolute` in document coordinates, directly below the bounding box of the selection, so it scrolls with the page.
- Width equals the selection's width, with a minimum of 240 px. If it would overflow the right edge of the viewport, it is shifted left to fit.
- Closes on a click outside the host element or on `Esc`.
- Placement and width are computed by a pure function from the selection box and the viewport size, so they can be unit-tested.

### 8. Build, project layout and tests

- TypeScript in strict mode with `@types/chrome`. No UI framework; the popup is plain DOM inside the shadow root.
- esbuild, driven by a small `scripts/build.mjs`, bundles three entry points (service worker, page content script, Google Translate content script) into `dist/` and copies `manifest.json`. `tsc --noEmit` checks types, since esbuild does not.
- ESLint with typescript-eslint, added to the existing lint-staged pre-commit hook next to markdownlint.
- Scripts: `npm run build`, `npm run dev` (rebuild on change), `npm run typecheck`, `npm run lint`, `npm test`.
- `dist/` is gitignored. It is built inside the Dev Container and, because the workspace is shared with the host, loaded on the host browser with "Load unpacked"; the extension is reloaded by hand after each build.

Every file is named for what it does, including the entry points; there is no `index.ts`, so files stay recognisable when many are open at once.

```text
src/
  manifest.json
  background/
    service-worker.ts                  entry: shortcut -> active tab; translate requests -> provider
    translate-tab-finder.ts            choose / open / prepare the Google Translate tab
  content/
    page/
      page-content.ts                  entry: selection, current request id, 10 s timer
      popup-view.ts                    popup in Shadow DOM, Retry, Esc, outside click
      popup-layout.ts                  popup position and width (pure)
    google-translate/
      google-translate-content.ts      entry: receives gt-translate, answers
      google-translate-dom.ts          selectors; clear, type, wait for first text
  providers/
    translation-provider.ts            TranslationProvider, TranslateResult
    google-translate-page-provider.ts  the provider of decisions 4 and 5
  shared/
    messages.ts                        message types between the parts
    languages.ts                       default languages, lang attribute map
    translate-errors.ts                TranslateError enum, popup error messages
tests/
  unit/                                mirrors src/, e.g. unit/content/page/popup-layout.test.ts
  fixtures/
    google-translate-page.html         HTML that imitates the Google Translate page
  manual-checklist.md                  checks on real Chrome and Edge
scripts/build.mjs
dist/                                  build output (gitignored)
```

Tests are kept apart from the code in `tests/`: Vitest only looks there, and the build only bundles `src/`.

- Unit tests with Vitest and happy-dom: `popup-layout.ts` (selection width, minimum width, keeping inside the viewport); newest-request-wins and the 10-second timeout with fake timers; `translate-tab-finder.ts` against a mocked tab list (window order, then tab order, state check, a tab on `translate.google.com.vn` not counted); `google-translate-dom.ts` against the HTML fixture (clear then type, done on first text, `superseded`).
- A manual checklist (`tests/manual-checklist.md`) on real Chrome and Edge: every spec scenario, the Google Translate tab in the background, in another window and in a minimized window, a long paragraph, and a user-opened tab set to another target language.

Alternatives considered: Vite with a CRX plugin (automatic reload, but more dependencies and a third-party plugin deciding the packaging); Playwright end-to-end tests now (depend on the live Google page and break when it changes).

## Risks / Trade-offs

- [Google changes its page structure] -> All selectors in one module; the failure shows a reason and Retry until the extension is updated.
- [The browser throttles hidden tabs: a background tab, a minimized or covered window, a tab hidden for more than about 5 minutes. Our observer is not affected, but Google's own timers may be delayed, adding about 1 s or holding the result until the tab is shown] -> Measure this first on real Chrome and Edge. If Google does not translate while hidden, revisit the method; the provider interface keeps that change away from the popup.
- [The extension changes a Google Translate tab the user opened: replaces its text, and navigates it once if its domain, languages or mode differ] -> Accepted in the spec (tabs the user opened are included).
- [A Google Translate tab opened before the extension was installed, updated or reloaded has no content script] -> The request fails with a reason and Retry; it works again once the tab reloads (including the one-time navigation when its state differs). Automatic injection is not part of this change.
- [The tab is discarded or frozen by the browser] -> The request fails or times out and shows Retry. No automatic recovery in this change.
- [Google shows an "unusual traffic" check or captcha] -> The page elements are missing or no result arrives, so the user sees a failure or a timeout with Retry; there is no dedicated message for it.
- [The service worker is stopped mid-request] -> The 10-second timer on the web page still fires and shows Retry.
- [Window order relies on `windowId` increasing with the order windows were opened] -> True in current Chrome and Edge within a browser session; covered by the manual checklist.
- [A selection near the bottom of the viewport puts the popup below the visible area] -> The spec places the popup below the selection; the user scrolls. The popup is not flipped above.
- [The measurements in the Context were taken on `translate.google.com.vn`, not on `translate.google.com`] -> Re-check the selectors and timings on `translate.google.com` before building on them.
- [Waiting for an empty result before typing adds about 35-50 ms] -> Accepted, because it makes the result unambiguous.

## Migration Plan

None: this is the first version of a new extension. It is installed with "Load unpacked" from `dist/` and removed from the browser's extension page.

## Open Questions

- How does the Google Translate page show that it could not translate (an error icon exists, hidden, in the result area)? This decides when the Google Translate content script answers `no-result` instead of waiting until the 10-second timeout.
- Does a long paragraph arrive in pieces, so that "done on first text" returns only part of it? Checked during implementation; if so, the done check is adjusted inside `google-translate-dom.ts`.
