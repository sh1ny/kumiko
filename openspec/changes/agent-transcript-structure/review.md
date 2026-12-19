# Review

## Metadata

- **Change:** `agent-transcript-structure`
- **Round:** 6
- **Tier:** FULL
- **Prior round:** APPROVE_WITH_CHANGES — required changes applied.
- **Scope:** Amendment mapping Codex `commandExecution.command` and `cwd` to structured input, including the new *Command too wide for the pane* scenario.
- **Reviewer:** OpenAI Codex

## Findings

### Critical (blocking)

None.

The mapping fits D1 and D2. The adapter already requires both `command` and `cwd` to be strings (`packages/host/lib/src/agent/runtime_driver.dart:2030-2036`). Neither field requires inference or a change to native admission.

The amendment uses the existing negotiated input field. It introduces no new protocol field, event type or resource allowance.

### Moderate

#### M16. The scenario promises the whole command without qualifying the input bound

**Location:** `specs/agent-sessions/spec.md:48-50`, *Command too wide for the pane*; `design.md` D3 and D10; `specs/desktop-host-protocol/spec.md`, *Normalized fields have fixed byte bounds*.

The scenario requires:

> the event's input holds `command` with the whole command

A command wider than the pane can also exceed the 1 KiB encoded input-value bound. For example, a 2 KiB ASCII command satisfies the scenario's precondition but must be clipped under D3.

Likewise, a command containing a known run secret must not appear verbatim, even when it fits the byte bound.

The scenario should isolate **visual truncation** from protocol clipping and redaction. Otherwise, a conforming implementation can fail its literal expectation.

**Required resolution:** Qualify the fixture so the command fits the encoded input-value bound and contains no run secret. For example:

```markdown
#### Scenario: Command too wide for the pane
- **WHEN** Codex starts a command in working folder `/repo` whose text exceeds the available header width but fits within 1 KiB of encoded JSON string contents and contains no run secret
- **THEN** the event's input holds `command` with the whole command and `cwd` `/repo`, and the open card shows the whole command even though the header cuts it off
```

This preserves the intended behavior without introducing an exception to D3 or D10.

### Suggestions

#### S1. The existing resource bounds accommodate both entries

Both names fit the 64-byte allowance. Two values of at most 1 KiB each, including their entry wrappers, fit comfortably within the 4 KiB encoded input-list allowance.

The conversion inspects two entries, well below the 256-entry inspection limit. The subject remains independently derived from the native command, as *Tool input becomes named entries* requires.

No resource-table or budget amendment is necessary.

#### S2. Both values must follow the existing redaction path

The working folder is newly visible in this card, but the design does not prohibit displaying native filesystem paths. The amendment exposes neither the complete native item nor `commandActions`.

D10 already covers both mapped input values. The mapper must derive them from the native strings, redact them and then apply their encoded bounds. In particular, it should not derive the command input from the already-clamped legacy title.

A Codex fixture containing a known run secret in both `command` and `cwd` would provide useful regression coverage for this route.

#### S3. The visual behavior is deterministically testable

A widget fixture can constrain the pane width, supply a command with a distinctive trailing argument that fits the protocol bound, and verify that opening the card reveals that argument.

The host fixture should independently verify the two named values. Neither test requires a timing assertion or a particular screen resolution.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **M16 — Qualify the wide-command scenario:** Specify a command that exceeds the available header width, fits the 1 KiB encoded input-value bound and contains no run secret. Retain the existing clipping and redaction contracts unchanged.

CHANGES_APPLIED: yes