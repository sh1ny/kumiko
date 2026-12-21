# Spec Delta

## ADDED Requirements

### Requirement: Settings shares one Windows caption with native window controls

On Windows, Settings SHALL present one themed caption with the menu mark, `Kumiko — Settings` and a highlighted gear beside the native minimize, maximize or restore, and close buttons. Windows SHALL keep its own button metrics and corners even at s5. Leaving Settings SHALL restore the ordinary workbench caption. Linux and macOS SHALL keep their native captions and show the Settings tools in the client. Source: item 588, D61 and ADR 0020.

#### Scenario: Open and return on Windows

- **WHEN** Settings opens on Windows and the user opens the hamburger menu, dismisses it and uses the gear with no edits
- **THEN** the menu offers Agents and Back to workbench, there is no second title strip, and the gear returns to the ordinary Kumiko window with its original caption and workbench entry gear

#### Scenario: Native close with work in progress

- **WHEN** the user presses the Windows caption X with Settings open and a busy terminal underneath, then cancels the quit dialog
- **THEN** Kumiko asks about the terminal, the window stays open on the same Settings page, and the highlighted gear and native buttons remain usable

#### Scenario: Window metrics change

- **WHEN** the user moves Settings to a display with a different scale, maximizes, restores and resizes it
- **THEN** the tools stay clear of all native buttons, the empty caption area still drags and double-clicks to toggle maximize, and resize edges and native system commands still work

#### Scenario: A late transition completes

- **WHEN** the user closes Settings or reopens it before a previous caption change finishes
- **THEN** the caption, menu and gear match only the final page and no previous control intercepts workbench input

#### Scenario: Windows cannot supply the shared caption

- **WHEN** Windows rejects the shared caption or cannot provide usable native button bounds
- **THEN** the runner reports the failure, keeps or restores ordinary native controls and does not add a second Windows title strip, and the in-page Close, section navigation and Settings shortcut remain usable

#### Scenario: Other desktop platforms

- **WHEN** Settings opens on Linux or macOS
- **THEN** the OS keeps its normal title bar and the client shows the Settings menu, title and highlighted gear without duplicating window buttons
