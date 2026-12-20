# Spec Delta

## MODIFIED Requirements

### Requirement: Project operations require a compatible host
The desktop and host SHALL negotiate protocol 5 only and require `projectFrame` for project operations. Discovery and local branch listing SHALL be read-only and paged within the control limit. Replies SHALL identify their check generation. The host SHALL accept only a current verified target, never arbitrary Git options or an executable supplied by the desktop. Source: D56, ADR 0002.

#### Scenario: Discovery spans replies
- **WHEN** 300 worktree records with 4 KiB paths exceed one control reply
- **THEN** the desktop can read every row of the same generation across bounded replies while unrelated control requests still complete

#### Scenario: Stale or incompatible peer
- **WHEN** the peer speaks only version 4, lacks the capability or presents a stale discovery handle
- **THEN** negotiation or the operation fails explicitly before any project mutation and a stale page cannot alter the current tree

## ADDED Requirements

### Requirement: Runtime profile changes answer with the current list

Saving, removing, resetting a profile, setting a default and setting the all-agents level SHALL each run as one store transaction. It SHALL make the change, build the full runtime list from its own reads, check that it fits one control message, and only then commit. The answer SHALL be that list. A refusal SHALL mean that nothing was committed. A retried save SHALL keep the form's profile id.

#### Scenario: Save answers with the list

- **WHEN** the desktop saves `claude-long`
- **THEN** the answer holds the list with `claude-long` in it and a generation greater than the list before

#### Scenario: Refused change

- **WHEN** the host refuses a save because an argument sets Permissions
- **THEN** the error names the argument and field, and the next list has the same generation and content as before

#### Scenario: List cannot be built after the change

- **WHEN** a save would make the encoded list exceed one control message
- **THEN** the save is refused, the profile is not stored, and the generation is unchanged

#### Scenario: Retried save keeps the profile identity

- **WHEN** the connection is lost after a save was sent, and the user saves the same form again after reconnecting
- **THEN** one profile with the form's id is stored, holding the form's values

### Requirement: Every runtime list carries a generation

Every runtime list SHALL carry a generation that the host raises with every committed change to the list in this host run, including a list request that writes a default and a change in reported models. The desktop SHALL show a list only when its generation is at least the shown one, and a failed list request SHALL leave the shown list in place.

#### Scenario: Older list arrives late

- **WHEN** the desktop has shown the list of generation 8 and then receives the answer to an earlier list request with generation 7
- **THEN** the desktop keeps showing generation 8

#### Scenario: Failed list request keeps the shown list

- **WHEN** the desktop shows generation 8 and a later list request fails
- **THEN** the desktop still shows generation 8, with the error beside it

#### Scenario: Model report raises the generation

- **WHEN** a Claude Code session reports a model list different from the one held, and the desktop then lists
- **THEN** the list carries the new models and a generation greater than the one before the report

### Requirement: The runtime list reports what each profile will run with

The list SHALL report each profile's effective level, any level it replaces, model, effort and how they are applied. If Kumiko does not apply settings, it SHALL report why, with no level. It SHALL report managed arguments once per flag with field and count, tell whether each built-in is edited, and report edits kept for undetected built-ins separately. The whole list SHALL fit one control message, including every per-entry field.

#### Scenario: Largest list

- **WHEN** 64 user profiles of the maximum encoded size with strings that need escaping, stored before this version with every OMP managed argument, three built-ins at their composed size limit with 4 KiB detected paths, and the largest model lists are listed
- **THEN** the encoded list is within the 1 MiB control message limit, and the desktop decodes every profile in it

#### Scenario: One flag repeated with different values

- **WHEN** an OMP profile stored before this version holds `--approval-mode=never` and later `--approval-mode=always-ask`
- **THEN** the list reports `--approval-mode` once, with a count of two and no lossless conversion

### Requirement: Each profile carries a fingerprint of its launch

Each listed profile SHALL carry a fingerprint of its resolved launch inputs: executable, complete arguments, environment and, when Kumiko applies settings, the native settings it passes. Unapplied settings, the requested level when it resolves to an equivalent native mode, and the stored profile revision SHALL NOT change the fingerprint. A **Start anyway** run SHALL fingerprint the launch without Kumiko's settings.

#### Scenario: Inherited level changes the fingerprint

- **WHEN** an OMP profile follows the all-agents level and the level changes from Full access to Ask
- **THEN** the profile's fingerprint in the next list differs from the one before, while a profile that sets its own level keeps its fingerprint

#### Scenario: Same native mode keeps the fingerprint

- **WHEN** an OMP profile follows the all-agents level and the level changes from Accept edits to Approve for me
- **THEN** its fingerprint is unchanged, and the list reports Accept edits used in place of Approve for me

#### Scenario: Codex fingerprint ignores the level

- **WHEN** the all-agents level changes and Kumiko does not apply Codex settings
- **THEN** the Codex built-in's fingerprint is unchanged, and the list reports its settings as not applied

#### Scenario: Start anyway fingerprints the launch without settings

- **WHEN** a Claude Code session starts with **Start anyway** on an adapter not qualified for settings
- **THEN** its settings event reports Kumiko's settings as not applied, with a fingerprint over the executable, arguments and environment only

### Requirement: Each run reports its applied settings once on its event channel

For each start and Continue, the host SHALL put exactly one settings event on that run's event channel after the desktop attaches: level, model and effort, each with how it is applied, and the run's fingerprint; or that Kumiko's settings were not applied and why. Its delivery SHALL NOT hold back control messages, so the ready state may arrive first. A session that fails while applying settings SHALL report the failure in place of the settings.

#### Scenario: Ready arrives first

- **WHEN** a Claude Code session's settings are confirmed, and the desktop receives the ready state while the settings event still waits for event-channel credit
- **THEN** the desktop accepts no prompt until it has processed that settings event, and then accepts one

#### Scenario: Desktop attaches late

- **WHEN** the desktop attaches to a new Claude Code session only after receiving the start answer
- **THEN** the settings are applied after the attach, and the chat shows the applied settings exactly once

#### Scenario: Failure while applying

- **WHEN** the adapter refuses the effort during a start
- **THEN** the desktop receives the failure naming the effort, and no applied settings or ready state for that session

#### Scenario: Two runs of one saved chat

- **WHEN** a saved chat is continued, stopped and continued again
- **THEN** each run's chat line comes from that run's own event channel, and the first run's settings are never shown for the second
