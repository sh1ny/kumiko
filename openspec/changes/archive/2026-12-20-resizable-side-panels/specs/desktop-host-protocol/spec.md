# Spec Delta

## ADDED Requirements

### Requirement: Panel widths travel beside the workbench save
`workbench/save` SHALL accept an optional `panelWidths` object with optional `sidebar` and `sessions` numbers, and `project/preferences` SHALL return them. Each number MUST be finite and above 0, with no other keys; else the save is refused as invalid parameters. The field SHALL count against neither the workbench snapshot bound nor the 16 KiB hidden-panel allowance. The protocol stays at 3; a peer without `panelWidths` keeps working, without saved widths. Source: ADR 0022, ADR 0024.

#### Scenario: Widths round trip
- **WHEN** the desktop saves with `panelWidths` `{"sidebar": 360, "sessions": 420}` and then reads preferences for the new revision
- **THEN** the preference result carries the same two widths

#### Scenario: Widths beside a full hidden-panel list
- **WHEN** a `workbench/save` request carries a hidden-panel list of exactly 16 KiB and `panelWidths` with both widths at the largest finite value
- **THEN** the request decodes, both widths are kept, and the hidden-panel list is not refused for its size

#### Scenario: Malformed widths
- **WHEN** a save carries `panelWidths` with a string, a negative number or an unknown key
- **THEN** the host answers invalid parameters and stores nothing from that save

#### Scenario: Older desktop
- **WHEN** a desktop built before this change saves without `panelWidths` and reads preferences
- **THEN** the save succeeds, the stored widths are unchanged, and the desktop ignores the field in the preference result
