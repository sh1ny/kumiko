# Spec Delta

## MODIFIED Requirements

### Requirement: OMP interactive requests are declined until supported

Kumiko SHALL offer only OMP's exact one-shot approval and denial for recognized native approval requests on an admitted root turn. It SHALL start each session with the native approval mode for its Permissions level (agent-runtimes) and otherwise leave OMP's policy in force, decline other interactive requests and take no action on display-only requests. Source: direction D6 and D37; owner decision S1; owner answer 3 of 2026-12-19 (profile-settings).

#### Scenario: Tool approval requested

- **WHEN** OMP sends a recognized approval request on the admitted root turn
- **THEN** the chat shows OMP's supplied approval details and offers only the exact one-shot choice and `Deny`. Only choosing one sends its exact native value to that request. No remembered choice is offered or sent.

#### Scenario: Unrecognized or incomplete approval

- **WHEN** the request shape or options are not recognized, the supplied details cannot be displayed safely within the bound, or no pending slot is available
- **THEN** no approval card with an enabled choice appears, the host sends cancellation for that request and the chat shows a bounded reason

#### Scenario: Open URL request

- **WHEN** OMP sends a request to open a URL
- **THEN** no browser or process is opened and no answer grants anything

#### Scenario: Request after the turn

- **WHEN** OMP asks for interaction during launch, before prompt admission, after the turn has ended or while the run is stopping
- **THEN** the host cancels the request without waiting for an answer and gives the bounded decline notice when the chat can still show notices

#### Scenario: Non-approval dialogs remain unavailable

- **WHEN** OMP sends an ordinary select, confirm, input, editor or other unsupported interactive request
- **THEN** the host sends cancellation, never a choice, input, or a timed-out answer that would accept defaults, and the chat shows a bounded decline notice

#### Scenario: Native policy remains in force

- **WHEN** an OMP session is open, including when native policy allows an operation without asking
- **THEN** the chat explains that the approval mode Kumiko chose for the session decides when OMP asks, and that Kumiko does not sandbox the runtime. Kumiko passes only that session's `--approval-mode`, changes no other OMP setting, and creates no synthetic permission request for a tool that OMP does not ask about.
