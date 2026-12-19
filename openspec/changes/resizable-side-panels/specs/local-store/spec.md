# Spec Delta

## ADDED Requirements

### Requirement: Panel widths are stored with the workbench revision
The host SHALL store the Projects and Sessions widths from a workbench save in the same transaction and at the same revision as the snapshot, and return them with the loaded workbench. A save without a width SHALL clear that stored width. The store version MUST NOT change, and a host without this change SHALL open the store and ignore the widths. Stale or refused saves MUST NOT change them. Source: ADR 0022 decision 2, ADR 0023.

#### Scenario: Widths saved and loaded
- **WHEN** the desktop saves a snapshot with Projects 360 and Sessions 420 at revision 12 and the host restarts
- **THEN** the load returns revision 12 with Projects 360 and Sessions 420

#### Scenario: Reset clears a width
- **WHEN** a snapshot at revision 13 has no Sessions width after one was stored
- **THEN** the next load returns no Sessions width and keeps the Projects width of revision 13

#### Scenario: Stale snapshot
- **WHEN** a snapshot at revision 11 with other widths arrives after revision 12 was stored
- **THEN** it is refused as stale and the stored widths stay 360 and 420

#### Scenario: Invalid width in a snapshot
- **WHEN** a snapshot carries a width that is not a finite number
- **THEN** the save is refused as an invalid layout and nothing in the store changes

#### Scenario: Store opened by an older host
- **WHEN** a store holding widths is opened by a host built before this change
- **THEN** that host opens it at the same store version, loads the layouts and ignores the widths
