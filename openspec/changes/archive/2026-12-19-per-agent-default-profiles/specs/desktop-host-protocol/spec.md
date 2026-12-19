## MODIFIED Requirements

### Requirement: Project operations require a compatible host
The desktop and host SHALL negotiate protocol 4 only and require `projectFrame` for project operations. Discovery and local branch listing SHALL be read-only and paged within the control limit. Replies SHALL identify their check generation. The host SHALL accept only a current verified target, never arbitrary Git options or an executable supplied by the desktop. Source: D56, ADR 0002.

#### Scenario: Discovery spans replies
- **WHEN** 300 worktree records with 4 KiB paths exceed one control reply
- **THEN** the desktop can read every row of the same generation across bounded replies while unrelated control requests still complete

#### Scenario: Stale or incompatible peer
- **WHEN** the peer speaks only version 3, lacks the capability or presents a stale discovery handle
- **THEN** negotiation or the operation fails explicitly before any project mutation and a stale page cannot alter the current tree
