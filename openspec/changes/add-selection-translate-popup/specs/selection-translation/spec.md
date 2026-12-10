# Spec Delta

## Purpose

Lets a user translate the text they have selected on a web page with a keyboard shortcut, and read the result in a popup next to the selection without leaving the page.

## ADDED Requirements

### Requirement: Shortcut translates the selected text

The system SHALL translate the text currently selected on the page when the user presses the translation shortcut. The default shortcut SHALL be `Alt+Shift+T`, and the user MUST be able to change it in the browser's extension shortcut settings.

#### Scenario: Translate selected text with the default shortcut

- **WHEN** the user has selected a piece of text on a web page and presses `Alt+Shift+T`
- **THEN** the system starts translating the selected text

#### Scenario: Shortcut pressed with no text selected

- **WHEN** the user presses the translation shortcut while no text is selected
- **THEN** the system does nothing and shows no popup

### Requirement: Popup appears at once in a loading state

The system SHALL show a popup immediately after the shortcut is pressed, placed directly below the selected text, with the loading text `Translating...`. When the translation arrives, the popup SHALL replace the loading state with the translation.

#### Scenario: Popup shows while the translation is in progress

- **WHEN** the user presses the translation shortcut with text selected
- **THEN** a popup appears directly below the selection showing `Translating...`

#### Scenario: Translation arrives

- **WHEN** the popup is showing `Translating...` and the translation arrives
- **THEN** the popup shows the translation in place of the loading text

### Requirement: Popup width follows the selection

The popup width SHALL match the width of the selected text, and SHALL NOT be narrower than a minimum width.

#### Scenario: Selection wider than the minimum

- **WHEN** the selected text is wider than the minimum popup width
- **THEN** the popup width equals the width of the selected text

#### Scenario: Selection narrower than the minimum

- **WHEN** the selected text is narrower than the minimum popup width
- **THEN** the popup width equals the minimum popup width

### Requirement: A new selection replaces the translation in progress

If the user presses the translation shortcut again with a different selection while a translation is in progress, the system SHALL switch the popup to the new text and SHALL discard the earlier result.

#### Scenario: Second selection while the first is translating

- **WHEN** a translation is in progress and the user selects different text and presses the translation shortcut
- **THEN** the popup shows the loading state for the new text
- **AND** the result of the earlier translation is not shown

### Requirement: Timeout and failure show a reason and a retry button

If the translation does not arrive within 10 seconds, or the translation page cannot be opened, the system SHALL show the popup with a short reason and a `Retry` button. Pressing `Retry` SHALL translate the same selected text again.

#### Scenario: Translation takes longer than 10 seconds

- **WHEN** 10 seconds pass after the shortcut is pressed and no translation has arrived
- **THEN** the popup shows a short reason and a `Retry` button

#### Scenario: Translation page cannot be opened

- **WHEN** the translation page cannot be opened
- **THEN** the popup shows a short reason and a `Retry` button

#### Scenario: Retry after a failure

- **WHEN** the user presses `Retry` in a failed popup
- **THEN** the system translates the same selected text again and the popup shows the loading state

### Requirement: The popup closes on outside click or Escape

The system SHALL close the popup when the user clicks outside it or presses `Esc`.

#### Scenario: Click outside the popup

- **WHEN** the popup is open and the user clicks outside it
- **THEN** the popup closes

#### Scenario: Escape key pressed

- **WHEN** the popup is open and the user presses `Esc`
- **THEN** the popup closes

### Requirement: Extension text is in English

All text the extension shows to the user SHALL be in English, for example `Translating...`.

#### Scenario: Loading text

- **WHEN** the popup shows the loading state
- **THEN** the loading text is `Translating...`
