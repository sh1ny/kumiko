# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2 returned APPROVE_WITH_CHANGES. M1–M7 were satisfied except for N1, from M2: the refused-DWM path had no named diagnostics sink and no test seam. It also gave three suggestions, S1–S3: caption text contrast, high-contrast mode, and an HWND readback helper.
- **Reviewer:** cross-model CLI (Claude Code, claude-opus-5-5)
- **Reviewed:**
  - Change documents: `openspec/changes/theme-tokens/review.md` (round 2), `openspec/changes/theme-tokens/design.md`, `openspec/changes/theme-tokens/specs/desktop-appearance/spec.md`, `openspec/changes/theme-tokens/proposal.md` (targeted search for budget and caption wording).
  - Template: `openspec/schemas/specwright/templates/review.md`.
  - Desktop sources: `packages/desktop/lib/main.dart:1-70`, `packages/desktop/lib/spike_main.dart`.
  - Windows runner: `packages/desktop/windows/runner/main.cpp`, `packages/desktop/windows/runner/flutter_window.cpp`.
  - Test support: `packages/desktop/integration_test/support/windows_test_window.dart:60-119`.
  - Font assets: a tracked-file search for `*.ttf`/`*.otf` found none. The repository does not contain the fonts yet.

**Citations.** I checked every newly cited tracked range:

| Area | Cited range | What it shows |
|---|---|---|
| Startup sink precedent | `main.dart:31-33` | `debugPrint('The terminal engine did not load: $e')` inside the engine-init `catch` |
| Engine failure path | `main.dart:24-33,52-62` | Engine init with `debugPrint`; `Capability.terminal` is gated on `surfaceFactory` at `:61` |
| Console attachment | `main.cpp:12-14` | Attaches to a parent console, or creates one only under a debugger; an Explorer launch has no console |
| HWND helper | `windows_test_window.dart:80-97` | `runnerWindowClass` at `:80`; `ownedTopLevelWindows(pid)` at `:82-97` enumerates parentless windows owned by the PID |

**External references.** The Shippori Mincho link in Resource Bounds and the 17,213,820-byte figure come from Google Fonts metadata. I treated both as external and did not check them as tracked citations. The arithmetic is consistent: 17,213,820 B ≈ 16.42 MiB, which is above 16 MiB (16,777,216 B) and below 20 MiB (20,971,520 B). The DWMWINDOWATTRIBUTE link and the build-26300 readback result are still an external reference and a runtime observation.

## Findings

### Critical (blocking)

None.

### Moderate

**N1 recheck (from M2)**

- **Required Change 1 (diagnostics sink, audience, Windows 10, continuation): satisfied.**
  - **Named startup log:** `spec.md:30-31` now says "reports the failure to its startup log and still opens the Lattice client area". D5 "Startup failure" (`design.md:64`) says the production sink is `debugPrint`, citing `main.dart:31-33`. The T3 diagram (`design.md:133`) reads "Report failures via debugPrint, then runApp".
  - **Diagnostic details:** On a native failure, D5 returns the rejected attribute and its `HRESULT`. If the handler is absent, it reports a missing plugin and does not invent a native status. The Windows runner Failure row (`design.md:155`) repeats both.
  - **Audience:** D5 says the log "writes developer startup output, not a notification or durable user log". "Who finds out" now reads "Developer when startup output is attached", and cites `main.cpp:12-14` for the Explorer-launch case. The design does not present the log as something a user would see.
  - **Windows 10:** D5 and the Failure row both say that builds below 22000, including 21H2/22H2, take this path on every launch. D5 also says this does not change the OS minimum.
  - **Continuation:** D5 says "the helper reports the error and returns so the caller still runs the themed app". The Failure row says it "returns so the app opens its Lattice client area". The ordering still works: the handler is registered in `FlutterWindow::OnCreate` before the message loop (`flutter_window.cpp:30-38`, `main.cpp:30-39`). Dart awaits the reply before `runApp`, so no first frame, and therefore no `Show`, can happen before the reply.
- **Required Change 2 (test seams): satisfied.**
  - **Shared injectable function:** D5 (`design.md:63`) names one shared `configureWindowsCaption`, used by the workbench and debug-spike entry points. It takes the bundle, the local runner channel and the startup log sink, and is awaited before `runApp` on Windows.
  - **Three method-channel tests:** Risks (`design.md:192`) uses a mocked channel and a recording sink:
    - A success reply completes with no failure log.
    - A `PlatformException` reports the attribute and `HRESULT`.
    - A `MissingPluginException` reports the missing handler.
    - Both failure cases complete. The tests do not use elapsed-time waits, which is consistent with ADR 0017.
  - **Native runner success and readback:** Risks drives the real handler under real DWM. It reads the immersive boolean back through `ownedTopLevelWindows(pid)`, which keeps the readback out of the production channel. It also says that neither the bool nor call success proves the rendered colour, and relies on actual-window screenshots and the owner walk with Windows apps set to light.
  - **Rollback branch:** Risks says "Verify the rare single-attribute rollback branch by source review: do not add a shipped fault seam for it." That makes the branch explicitly code-review only, which was one of the two allowed options.

**Adopted suggestions: all three are reflected.**

- **S1:** D4 "Windows caption" (`design.md:55`) adds the projected caption foreground/background pair to the 4.5:1 text gate.
- **S2:** D5 (`design.md:63`) says Windows may substitute accessibility colours under a high-contrast system theme. The spec scenario (`spec.md:25`) is limited to "a standard light or dark OS theme", so high-contrast rendering does not count against it.
- **S3:** Risks cites the process-local `ownedTopLevelWindows(pid)` helper at the correct range.

**Font-budget correction: satisfied, with no other changes.**

- Resource Bounds (`design.md:164`) raises the cap to 20 MiB.
- It still names the same weights: Inter 400/500/600/700, JetBrains Mono 400/600 and Shippori Mincho 600/700.
- It states that the two unmodified Shippori Mincho faces occupy 17,213,820 bytes, requires keeping their glyph coverage, and links the upstream source.
- The release asset check still rejects a build over the budget.
- There is no leftover 16 MiB wording in the design or the proposal.
- This leaves about 3.76 MB for the six Inter and JetBrains Mono static faces. Since no fonts are tracked yet, the asset check at apply time is the enforcement point. I found no concrete issue with that.

M1–M7 were not reopened.

### Suggestions

None.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **(N1, from M2)** Name the diagnostics sink, its audience, the Windows 10 path and startup continuation. **Satisfied:** `spec.md:30-31`; `design.md:64,133,155`.
2. **(N1, from M2)** Add the shared injectable startup function, the three mocked-channel outcomes, the native runner success and readback test, and an explicit code-review-only check for the single-attribute rollback. **Satisfied:** `design.md:63,192`.

CHANGES_APPLIED: yes

## Rebuttals