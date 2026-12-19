# Spec Delta

## MODIFIED Requirements

### Requirement: OMP versions below the minimum are refused before spawn

Before spawning a session process, the host SHALL identify the OMP version with a bounded, contained version probe and SHALL then re-check that the executable did not change. The minimum SHALL be the higher of the protocol minimum (18.20.1) and the settings minimum recorded from the owner-approved live settings probe. Full OMP qualification SHALL NOT gate admission. A version below the minimum, or an unreadable version, SHALL refuse the start with the version, the minimum it misses or the reason named. Versions at or above the minimum SHALL NOT need an exact-version allowlist.

#### Scenario: Supported version

- **WHEN** the probe reports the settings minimum itself, or a newer version that has no qualification record of its own
- **THEN** the session process is spawned and the session records that exact version

#### Scenario: Version too old

- **WHEN** the probe reports a version below the protocol minimum 18.20.1
- **THEN** start is refused naming the version and the protocol minimum, no session process is spawned and no saved record is created

#### Scenario: Probe fails

- **WHEN** the probe times out, exits non-zero, writes more than its output bound, or prints no recognisable version
- **THEN** start is refused with that reason, the probe's process tree is settled and no session process is spawned

#### Scenario: Executable replaced after the probe

- **WHEN** the executable's identity changes between the probe and the spawn
- **THEN** start is refused as changed during start and no session process is spawned

#### Scenario: Version below the settings minimum

- **WHEN** the probe reports a version at or above 18.20.1 but below the settings minimum
- **THEN** start is refused naming the version and the settings minimum, no session process is spawned and no saved record is created

### Requirement: Real OMP qualification is recorded separately from regression tests

Full OMP qualification SHALL require an explicit owner-approved Windows desktop walk for one exact installed OMP version. Approval for the live walk SHALL be separate from build approval. The record SHALL identify the approval, version, OS, Kumiko revision and model, and distinguish observed results from contract differences and unobserved behavior. Fixtures SHALL NOT stand in for a real observation.

The settings minimum SHALL be established separately by an owner-approved live settings probe of one exact installed OMP version. Each trial SHALL use Kumiko's launch order: `--approval-mode=<mode> --model=<model> --thinking=<effort>` before the profile arguments, including `--config <scratch overlay>` then `--mode rpc`. The overlay's `tools.approvalMode` SHALL be chosen to change at least one of the trial's expected outcomes if the overlay wins. With `always-ask`, a scratch file edit SHALL ask. With `write`, a scratch file edit SHALL run without asking and a scratch shell command SHALL ask. With `yolo`, a scratch shell command SHALL run without asking. A missing observation SHALL be recorded as unverified, and no settings minimum SHALL be set unless all three trials pass.

The probe approval SHALL be separate from build approval and desktop walk approval. The record SHALL identify the approval, exact version, OS, Kumiko revision, argv order, model, effort and observations per mode. Neither these probes nor fixture runs SHALL count toward full OMP qualification. Admission SHALL remain based on the version minimum and the native protocol.

#### Scenario: Approved Windows desktop walk completes

- **WHEN** the approved walk observes start, prompt, streaming, target retention, Stop, one-shot approval and denial, root tool activity, an authorized Kumiko tool call, exact Continue, history restore, a read-only child pane, close and ordinary quit
- **THEN** the record identifies the evidence for each result and qualifies only the observed version on Windows if every required result passed

#### Scenario: A required observation fails or does not occur

- **WHEN** the real walk disagrees with an expected result or cannot observe one
- **THEN** the record names the failed or unverified item and the reason; the attempt does not qualify the version, and neither fixture results nor another version's evidence changes that outcome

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
- **THEN** the chat explains that the approval mode Kumiko chose for the session decides when OMP asks, and that Kumiko does not sandbox the runtime. Kumiko selects the approval mode only through `--approval-mode`, makes no other approval-policy override, writes no OMP configuration file, and creates no synthetic permission request for a tool that OMP does not ask about.

#### Scenario: Model and effort alongside the approval mode

- **WHEN** an OMP session starts from a profile with a Model, Reasoning effort `high` and the level Ask, and OMP then asks to run a tool
- **THEN** OMP receives the approval mode, the model and the effort as start arguments, and the chat offers only OMP's one-shot approve and deny choices for that request

### Requirement: OMP configuration and sign-in stay native

Kumiko SHALL launch OMP with the user's own environment and OMP configuration plus the profile's overrides and its settings arguments (agent-runtimes), and SHALL NOT write OMP configuration, credentials or session files. Kumiko SHALL NOT copy inherited environment values into any record, log or desktop message. Text OMP itself emits is shown as OMP's output. Source: direction D20.

#### Scenario: User-configured provider

- **WHEN** the user's environment holds a provider key canary that OMP receives and does not echo
- **THEN** the canary appears in no saved record, host log, start result, state message or event that Kumiko sends

#### Scenario: Profile override does not leak

- **WHEN** an OMP profile sets an environment override and a terminal and another profile's session are started
- **THEN** neither of them sees that override
