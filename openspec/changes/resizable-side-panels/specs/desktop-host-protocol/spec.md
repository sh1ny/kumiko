# Spec Delta

## ADDED Requirements

### Requirement: Panel widths travel beside the workbench save
`workbench/save` SHALL accept an optional `panelWidths` object with optional `sidebar` and `sessions` numbers, and `project/preferences` SHALL return the stored widths the same way. Each number MUST be finite and above 0, and the object MUST hold no other keys; anything else SHALL be refused as invalid parameters. The protocol version SHALL stay 3, and a peer that does not send or read `panelWidths` SHALL keep working, without saved widths. Source: ADR 0022, ADR 0023.

#### Scenario: Widths round trip
- **WHEN** the desktop saves with `panelWidths` `{"sidebar": 360, "sessions": 420}` and then reads preferences for the new revision
- **THEN** the preference result carries the same two widths

#### Scenario: Malformed widths
- **WHEN** a save carries `panelWidths` with a string, a negative number or an unknown key
- **THEN** the host answers invalid parameters and stores nothing from that save

#### Scenario: Older desktop
- **WHEN** a desktop built before this change saves without `panelWidths` and reads preferences
- **THEN** the save succeeds, the stored widths are unchanged, and the desktop ignores the field in the preference result
