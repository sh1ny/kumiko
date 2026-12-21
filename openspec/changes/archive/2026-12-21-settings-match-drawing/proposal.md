# Proposal

## Why

M2's Settings page hides model and effort behind Edit, spends a line per launch path and pushes Codex controls below the fold. This correction advances the Lattice and UI evidence exit criteria with contrast and layout tests, planned/built pairs on Itsaplan 588 before the `[user]` Windows walk, and the milestone evidence check at close.

## What Changes

- Bind the whole Settings page to screens s2 and s5 of `design/profile-settings/index.html` at `c1a7ab1`. Replace the separate header, flat permissions row, path-first list and stacked editor shipped in PRs #72 and #77. The archived `2026-12-20-codex-session-speed/evidence/settings-fidelity/` comparisons show the baseline.
- Give Windows one Kumiko-drawn Settings caption with menu, title, highlighted gear and working minimize, maximize/restore and close controls. Restore ordinary native chrome on return. Keep the workbench status gear as an entry point and match the sidebar, compact editor and overview footer.
- Show effective settings, defaults and applicable actions together. Keep the current editable Codex controls when negotiated and the own-config state otherwise. Put the additional launch controls below the drawn fields.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `settings-window`: Specify the two layouts, navigation, compact status and recovery, effective summaries and field order.
- `desktop-appearance`: Specify the Windows Settings caption and the return to native workbench chrome.

## Impact

Desktop Flutter widgets, Lattice roles, the Windows runner and their tests. ADR 0025 supersedes ADR 0020 decision 5 for Windows Settings only. No new dependency, window, runtime capability, protocol, stored data or change to launch or quit policy. Keep D14, D20, D59 and D61 of `document-kumiko-direction`. The Settings menu is not the future workbench mode switch.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Correct the page as a whole

- **Choice:** The approved drawing binds placement, type, colour, wording and controls. The owner approved the caption and compact footer decisions on item 588. This supersedes the earlier latitude in `profile-settings` and the built Settings chrome, not the workbench outside Settings.
- **Rejected:** Changing the Codex fields alone leaves the list and navigation wrong. A second Windows title strip wastes editor height.
- **Reversal cost:** medium
- **Important:** yes, changes visible controls.
- **Chosen by:** user

### S2: Keep the current data and actions

- **Choice:** Keep PR #77's negotiated controls and permissions, the full editable command, and extra fields and actions. Use the bundled Lattice serif and keep contrast. The design records each approved difference from the drawing.
- **Rejected:** Reinstating inactive Codex controls or replacing saved commands with display names would misrepresent how the next chat starts. No new sections or changes to native agent configuration.
- **Reversal cost:** low
- **Important:** yes, affects settings users see.
- **Chosen by:** user
