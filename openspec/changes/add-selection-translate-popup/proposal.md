# Proposal

## Why

Reading a web page in a foreign language means copying text, switching to a translator in another tab, and switching back. A browser extension that translates the selected text in place, on a keyboard shortcut, removes that context switch.

## What Changes

- New browser extension for desktop Chrome and Edge (Manifest V3).
- A keyboard shortcut translates the text currently selected on the page. Default `Alt+Shift+T`; users can change it in the browser's extension shortcut settings.
- On the shortcut, a popup appears immediately, directly below the selection, in a "Translating..." state. Its width matches the selected text, with a minimum width so it is never too narrow. When the translation arrives, it replaces the loading state.
- Pressing the shortcut again with a different selection while a translation is in progress switches the popup to the new text; the earlier result is discarded.
- If the translation does not arrive within 10 seconds, or the translation page cannot be opened, the popup shows a short reason and a Retry button.
- The popup closes on a click outside it or on `Esc`. Pressing the shortcut with no text selected does nothing.
- All text shown by the extension is in English (for example, "Translating...").
- Translations come from the Google Translate web page (`translate.google.com`), opened in a background tab that is reused across translations instead of opening a new tab each time. The source language is detected automatically; the target language is Vietnamese for now.
- The translation method is replaceable: other methods (such as a translation endpoint or an API) can be added later without changing how the popup behaves.
- Out of scope for this change: settings page, choosing languages, translation history, translating a whole page, translating inside the browser's PDF viewer, a copy button, and translation methods other than the Google Translate page.

## Capabilities

### New Capabilities

- `selection-translation`: translating selected page text on a keyboard shortcut and showing the result in an in-page popup — trigger, popup placement and size, loading/result/error states, timeout and retry, replacing an in-progress translation, dismissing the popup, and English UI text.
- `translation-provider`: how a translation is obtained for a piece of text — the Google Translate web page in a reused background tab, automatic source-language detection with Vietnamese as the target, failure reporting, and a replaceable method so other providers can be added later.

### Modified Capabilities

None. The project has no existing specs.

## Impact

- **New code**: the extension itself — manifest, background service worker, a content script on web pages (selection and popup), and a content script on the Google Translate page (reading the translation). Build tooling and project layout are decided in the design.
- **Browser permissions**: a keyboard command, access to tabs, running on all web pages (to show the popup), and access to the Google Translate site.
- **Dependencies**: no runtime services of our own.
- **External system**: the Google Translate website, used through its page rather than an official API.
- **Risks**:
  - The extension depends on the structure of the Google Translate page; a change to that page can break translation until the extension is updated.
  - Google does not offer this page for automated use; frequent translations may trigger its "unusual traffic" checks or a captcha.
  - The background Google Translate tab is visible in the browser's tab strip.
