# Spec Delta

## ADDED Requirements

### Requirement: Panel widths are stored with the workbench revision
The host SHALL store the widths sent with a workbench save as two `setting` rows, in the same transaction and revision as the snapshot, and return them from the revision-matched preference read. Widths in a save SHALL replace both rows, deleting a side without a width; a save without widths SHALL leave them. They MUST NOT count against the snapshot bound. The store version MUST NOT change; older hosts ignore the rows. Stale or refused saves MUST NOT change them. Source: ADR 0022, ADR 0023.

#### Scenario: Widths saved and loaded
- **WHEN** the desktop saves revision 12 with Projects 360 and Sessions 420 and the host restarts
- **THEN** the load returns revision 12 and the preference read for revision 12 returns Projects 360 and Sessions 420

#### Scenario: Reset clears a width
- **WHEN** a save at revision 13 carries a Projects width of 360 and no Sessions width
- **THEN** the next preference read returns Projects 360 and no Sessions width

#### Scenario: Save from a desktop without widths
- **WHEN** a save at revision 14 carries no widths at all
- **THEN** the stored widths stay as they were at revision 13

#### Scenario: Stale snapshot
- **WHEN** a save at revision 11 with other widths arrives after revision 12 was stored
- **THEN** it is refused as stale and the stored widths stay 360 and 420

#### Scenario: Invalid width
- **WHEN** a save carries a width that is not a finite number above 0
- **THEN** the save is refused as invalid parameters and nothing in the store changes

#### Scenario: Workbench at its size limit
- **WHEN** a save carries a workbench snapshot of exactly the 384 KiB limit, hidden panels for 64 saved folders, and both widths at the largest finite value
- **THEN** the save is stored, and the next load holds back exactly the surfaces it holds back for the same store without widths

#### Scenario: Store opened by an older host
- **WHEN** a store holding widths is opened by a host built before this change
- **THEN** that host opens it at the same store version, loads the layouts and ignores the width rows
