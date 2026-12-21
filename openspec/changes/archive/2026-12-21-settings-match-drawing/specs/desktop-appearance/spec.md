# Spec Delta

## ADDED Requirements

### Requirement: Settings draws one Windows caption and its window controls

Windows Settings SHALL draw one caption with menu, title, gear and named, keyboard-accessible window buttons with hover, pressed and focus states. Windows SHALL retain native window operations. Leaving Settings SHALL restore ordinary chrome. Linux and macOS SHALL keep native chrome and place Settings tools in the client. Source: item 588 and ADR 0025.

#### Scenario: Open and return on Windows

- **WHEN** Settings opens at the drawing sizes on Windows and the user opens the hamburger menu, dismisses it and uses the gear with no edits
- **THEN** the menu offers Agents and Back to workbench, all three drawn window controls are visible and reachable by keyboard, there is no second title strip, and the gear returns to the ordinary native Kumiko caption

#### Scenario: Close with work in progress

- **WHEN** the user activates the drawn caption Close button or an OS quit command with a busy terminal underneath Settings, then cancels the quit dialog
- **THEN** Kumiko asks about the terminal and Cancel preserves the same Settings draft and caption

#### Scenario: Window metrics change

- **WHEN** the user moves Settings to a display with a different scale, minimizes, maximizes, restores or resizes it
- **THEN** the window buttons stay clear of all other tools and report the current native state, unused caption space drags and double-clicks to toggle maximize, right-click opens the system menu, and resize edges remain usable
- **AND** pointer, keyboard and accessibility activation each request the corresponding OS command only once

#### Scenario: A dialog is open in Settings

- **WHEN** a Flutter dialog is open over Settings on Windows
- **THEN** window controls and caption drag remain available, Settings menu and gear do not accept input, and a duplicate quit does not replace the dialog already coordinating exit

#### Scenario: Windows High Contrast changes

- **WHEN** Windows enables High Contrast with Settings open and later disables it
- **THEN** the same caption and controls stay in place, using system colors for the background, text, controls and interaction states until Lattice colors return

#### Scenario: Start leaves maximized Settings

- **WHEN** the user starts an eligible profile from maximized Settings
- **THEN** ordinary native chrome returns without changing the outer window placement or maximize state

#### Scenario: A late transition completes

- **WHEN** the user closes Settings or reopens it before a previous caption change finishes
- **THEN** the caption and its hit targets match only the final page

#### Scenario: Windows cannot enable the Settings caption

- **WHEN** Windows rejects the drawn caption or cannot provide usable geometry
- **THEN** the runner reports failure, keeps or restores ordinary native controls without a second title strip, and in-page Close, section navigation and the Settings shortcut remain usable

#### Scenario: Other desktop platforms

- **WHEN** Settings opens on Linux or macOS
- **THEN** the OS keeps its normal title bar and the client shows the Settings menu, title and highlighted gear without duplicating window buttons