## ADDED Requirements

### Requirement: Project operations require a compatible host
The desktop and host SHALL negotiate protocol 3 only and require `projectFrame` for project operations. Discovery and local branch listing SHALL be read-only and paged within the control limit. Replies SHALL identify their check generation. The host SHALL accept only a current verified target, never arbitrary Git options or an executable supplied by the desktop. Source: D56, ADR 0002.

#### Scenario: Discovery spans replies
- **WHEN** 300 worktree records with 4 KiB paths exceed one control reply
- **THEN** the desktop can read every row of the same generation across bounded replies while unrelated control requests still complete

#### Scenario: Stale or incompatible peer
- **WHEN** the peer speaks only version 2, lacks the capability or presents a stale discovery handle
- **THEN** negotiation or the operation fails explicitly before any project mutation and a stale page cannot alter the current tree

### Requirement: Project mutations report their actual outcome
Open, create and forget SHALL be distinct requests. A refusal SHALL identify its cause. Creation SHALL distinguish a verified open from an uncertain write or a checkout created but not opened. Forget SHALL compare the expected membership and saved revision before deleting anything. Source: ADR 0003, ADR 0021.

#### Scenario: Preferences load separately
- **WHEN** a full workbench reply leaves no space for panel preferences
- **THEN** a separate revision-matched preference read restores them without holding back another layout, and a mismatched revision forces a fresh load before saving

#### Scenario: Verified open
- **WHEN** the host verifies and saves a new worktree
- **THEN** the reply identifies its saved folder and checkout, not just a successful subprocess exit

#### Scenario: Stale removal
- **WHEN** another saved folder has joined the project or the saved revision changed since the removal decision
- **THEN** the host refuses the stale request and retains all rows

#### Scenario: Lost creation result
- **WHEN** the connection breaks after creation was requested but before a reply
- **THEN** the desktop reports an unknown result and does not resend creation on reconnect
