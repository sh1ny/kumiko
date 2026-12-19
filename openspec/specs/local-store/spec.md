# local-store Specification

## Purpose

Keep Kumiko's durable local state in a host-owned, versioned store that only the profile's lock holder opens or migrates, and that is never silently reset (ADR 0003, D7, D29).

## Requirements

### Requirement: Only the lock holder opens the store
The host SHALL open or migrate the store only while it holds the profile lock. The desktop SHALL never open the store; it reads and changes durable state only through the host.

#### Scenario: Store opened after the lock
- **WHEN** a host starts and takes the profile lock
- **THEN** it opens the store in the profile directory and completes the handshake

#### Scenario: Host without the lock
- **WHEN** a host fails to take the profile lock
- **THEN** it does not open the store file, create it, or create its journal files

### Requirement: Migrations are versioned and transactional
The store SHALL record its schema version. At startup the host SHALL apply each pending forward migration in a transaction. A failed migration SHALL leave the store at its previous version and stop startup with a visible error.

#### Scenario: Fresh profile
- **WHEN** a host starts on a profile with no store
- **THEN** it creates the store at the current schema version

#### Scenario: Migration fails
- **WHEN** a migration step fails during startup
- **THEN** the store's schema version and contents are unchanged, the handshake reports a store-migration error, and the desktop shows it and offers no execution action

### Requirement: A store is never reset or downgraded
The host SHALL never delete, recreate or truncate an existing store to recover from an error. A store whose schema version is newer than the host supports SHALL be refused unchanged.

#### Scenario: Store from a newer Kumiko
- **WHEN** a host starts on a store whose schema version is newer than it supports
- **THEN** it does not modify the file, the handshake reports the store as newer than supported with both versions, and the desktop shows that error

#### Scenario: Store file cannot be opened
- **WHEN** the store file exists but cannot be opened or read as a database
- **THEN** the file is left in place unchanged, and the desktop shows a store error naming its path

### Requirement: The project frame preserves surface layouts
Version 9 SHALL add frame preferences without consulting Git or the filesystem for membership and without rewriting existing surface layouts, unreadable copies, notices, session targets or the old working set. Discovery alone SHALL create no durable folder, surface or preference. Older hosts SHALL refuse the upgraded store before writing. Source: ADR 0003, ADR 0021, D56.

#### Scenario: Existing surfaces
- **WHEN** a version 8 store includes Scratch, a saved empty folder, a split surface, a missing folder and a marked unreadable layout
- **THEN** the upgrade preserves all their stored data, selection, sidebar state and revision even when Git is unavailable, and a version 8 host refuses the result unchanged

#### Scenario: Earlier mixed tab
- **WHEN** a version 7 tab spans a root, its subfolder, a missing worktree and an unbound pane
- **THEN** the version 8 step splits it once into the four corresponding surfaces including Scratch, and version 9 leaves each pane ID, target and split notice intact

#### Scenario: Interrupted upgrade
- **WHEN** the version 9 step fails or is interrupted before commit
- **THEN** the last committed version and data remain intact with no partial preferences, and the next successful open resumes from that version

### Requirement: Frame preferences survive empty surfaces
The host SHALL persist panel visibility independently of the presence of tabs, under the same revision as the complete workbench save. Stale or failed saves MUST NOT partially change preferences or layouts. Source: D57 and ADR 0021.

#### Scenario: Last tab closed
- **WHEN** a saved folder's panel is hidden and the last tab closes before a successful save
- **THEN** the next load restores the hidden panel without needing a dummy tab

#### Scenario: Stale snapshot
- **WHEN** an older snapshot arrives after a newer panel change
- **THEN** the stored preferences and tabs remain those of the newer snapshot
