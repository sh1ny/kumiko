# Spec Delta

## ADDED Requirements

### Requirement: First-pass failures reflect fresh exit evidence
On POSIX, if unreadable processes remain unconfirmed after the first pass's bounded wait, the host SHALL check them together once more before the second marker listing, without another wait. Only kernel confirmation of full exit or PID reuse at that check SHALL clear an outstanding read failure. This does not relax the other conditions for stopping a unit. Source: D7, ADR 0001, #75.

#### Scenario: An exit during the last wait
- **WHEN** a process cannot be read, the last poll does not confirm its exit, and the check before the second listing confirms its full exit or replacement
- **THEN** it contributes no failure, verification still runs, and the host cleans the unit if termination is confirmed and the rest of the scan is clean

#### Scenario: The departed process left a marked child
- **WHEN** that check confirms the parent's exit and the second listing reveals a child with the unit's marker
- **THEN** the unit remains unresolved with `marked-survivor:<child pid>` if there is no higher-priority failure, and the verification pass sends no signal

#### Scenario: Only some exits are confirmed
- **WHEN** the check clears some but not all first-pass failures and verification completes without a listing failure or timeout
- **THEN** the scan reports `scan-unreadable:<pid>` for the first still-unconfirmed process in first-pass listing order, even if it is missing from the second listing

#### Scenario: Evidence remains unavailable
- **WHEN** the final check before verification cannot establish exit or replacement for an unreadable process, even if its snapshot is absent or reports a zombie, and the rest of the scan is clean
- **THEN** the unit stays unresolved with `scan-unreadable:<pid>` and the host refuses new work against its workspace

#### Scenario: Verification has its own pending process
- **WHEN** the fresh check clears all first-pass failures, the second pass finishes with an unreadable process, and the kernel confirms its exit during the final bounded wait
- **THEN** the process contributes no failure, there is no third marker listing, and the host cleans an otherwise confirmed unit
