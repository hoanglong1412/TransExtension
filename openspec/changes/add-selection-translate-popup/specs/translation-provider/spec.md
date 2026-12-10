# Spec Delta

## Purpose

Defines how the extension obtains a translation for a piece of selected text: from the Google Translate web page in a reused background tab, with automatic source-language detection and Vietnamese as the target, and with a translation method that can be replaced later.

## ADDED Requirements

### Requirement: Translations come from the Google Translate web page

The system SHALL obtain each translation from the Google Translate web page at `translate.google.com`. Tabs on other Google Translate domains, such as `translate.google.com.vn`, SHALL NOT be used.

#### Scenario: Text is translated through the Google Translate page

- **WHEN** the user requests a translation of selected text
- **THEN** the system obtains the translation from `translate.google.com`

#### Scenario: Only a tab on another Google Translate domain is open

- **WHEN** the user requests a translation and the only Google Translate tab open is on another domain, such as `translate.google.com.vn`
- **THEN** the system does not use that tab and opens `translate.google.com` in a background tab

### Requirement: The Google Translate tab is opened in the background and reused

The system SHALL open the Google Translate page in a background tab and SHALL reuse that tab for later translations instead of opening a new tab for each translation. When several Google Translate tabs are open, including tabs the user opened, the system SHALL use the first one in tab order, looking across all browser windows: windows are taken in the order they were opened, earliest first, and tabs within a window from left to right.

#### Scenario: First translation opens a background tab

- **WHEN** the user requests the first translation and no Google Translate tab is open
- **THEN** the system opens the Google Translate page in a background tab

#### Scenario: Later translation reuses the tab

- **WHEN** the user requests a translation and the Google Translate tab is already open
- **THEN** the system uses that existing tab and does not open another tab

#### Scenario: Several Google Translate tabs are open

- **WHEN** the user requests a translation and more than one Google Translate tab is open, in one or more browser windows, whether the extension or the user opened them
- **THEN** the system uses the leftmost of those tabs in the earliest-opened window that has one, and does not open another tab

### Requirement: Source language is detected automatically and the target is Vietnamese

The system SHALL detect the source language of the text automatically. The target language SHALL be Vietnamese.

#### Scenario: Source language detected

- **WHEN** the user translates text in any source language
- **THEN** the source language is detected automatically

#### Scenario: Target language is Vietnamese

- **WHEN** a translation is produced
- **THEN** the translation is in Vietnamese

### Requirement: Failures are reported to the popup

If a translation cannot be obtained, the system SHALL report the failure so that the popup can show a short reason.

#### Scenario: Translation cannot be obtained

- **WHEN** the system cannot obtain a translation for the selected text
- **THEN** the failure is reported to the popup

### Requirement: The translation method is replaceable

The system SHALL allow another translation method, such as a translation endpoint or an API, to be added later without changing how the popup behaves.

#### Scenario: Another method is added

- **WHEN** a new translation method is added to the system
- **THEN** the popup behaves the same as before for the user
