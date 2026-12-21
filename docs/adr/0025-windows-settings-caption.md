# ADR 0025: Windows Settings caption ownership

- **Status:** accepted
- **Date:** 2026-12-21
- **Source:** Itsaplan 588, “Yes, own bar and buttons”
- **Relation:** Supersedes [ADR 0020](0020-desktop-semantic-theme.md) decision 5 only for the Windows Settings caption. [ADR 0014](0014-app-exit-decisions-terminal-activity-and-local-drafts.md) decision 1 still governs app quit.

## Context

The approved Settings drawing needs one title bar at both window sizes. On Windows 11 build 26300.9974, a real Flutter runner probe retained native hit targets but the native glyphs did not paint normally while restored. A one-pixel top inset did not recover them; retaining the full resize inset exposed only clipped fragments. The owner saw all three buttons while maximized and confirmed caption dragging, then chose a drawn Windows Settings title bar.

## Decision

1. In Windows Settings, Kumiko draws the caption and its Minimize, Maximize or Restore and Close buttons. Give them keyboard focus, accessible names and hover, pressed and focus states. Use Lattice except while Windows High Contrast is enabled, when background, text, controls and interaction states use Windows system colors. Window controls and caption drag remain live over Flutter dialogs, which block only Settings tools and other client content. Gear and in-page Close still leave Settings through its draft guard, not app quit.
2. The existing runner remains responsible for native window commands, the system menu, drag, double-click, resize edges, DPI and maximized work-area geometry. Preserve Windows Snap Layouts over Maximize when available without weakening pointer, keyboard or accessibility actions; otherwise record the difference in the acceptance evidence. The drawn Close and OS close requests use the same exit coordinator.
3. Leaving Settings or failing to establish the mode restores ordinary Windows chrome. The ordinary Windows Lattice caption projection and Linux and macOS native captions are unchanged. Linux and macOS show Settings tools in the client without duplicating window controls.

## Consequences

This exception applies to one destination, not the workbench frame. The Windows runner and Flutter share a bounded window-lifetime caption state. Prove appearance and system behavior with the running Windows window, not only widget tests.
