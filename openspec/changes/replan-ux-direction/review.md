# Review

## Metadata

- Round: 59
- Prior round: Round 58, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `75d86af`. Static review. The 199 passing smoke checks and browser focus check were reported, not rerun.

## Findings

**Round 58 follow-up**

- **Resolved for failed or lost open replies.** D58 gives each launch a desktop-assigned ID and includes it in cleanup and reconciliation results. The planned test gives two launches in one checkout different outcomes and checks that each pane receives its own result. The crash window before the host records that ID is a separate finding below. `openspec/changes/document-kumiko-direction/design.md:675–677`; `openspec/roadmap.md:40`.
- **Resolved for settlement after the deadline.** The deadline is final for the view, whether the surface was reopened, pinned while hidden or left hidden. Late answers still settle the named shells. D58 and change 9 require a test that pins the hidden surface after the deadline and then delivers an idle settlement. `openspec/changes/document-kumiko-direction/design.md:677`; `openspec/roadmap.md:40`.
- **Resolved for Direction C's question route.** Clicking the question sets `achat:0` explicitly. The smoke case starts with Mori's Weekly plan open and checks that the click opens the Home composer. `design/ux-pass-2026-11/_src/c.html:69–80`; `design/ux-pass-2026-11/_src/kit.js:589–596`; `design/ux-pass-2026-11/_src/smoke.mjs:1521–1525`.
- **Resolved in the M2 exit criterion.** It now covers a turn that starts and finishes between the desktop's last check and host admission, and points to D58 and change 9. `openspec/roadmap.md:22,40`.
- **Resolved for Direction C's conversation rows.** They are native buttons with their own conversation indexes. The smoke cases check the markup and click destinations, not browser keyboard activation. `design/ux-pass-2026-11/_src/c.html:93`; `design/ux-pass-2026-11/_src/smoke.mjs:1515–1525`.

### Critical (blocking)

None.

### Moderate

- **D58 leaves a crash window before the launch ID is durable.** It puts the launch ID on the containment unit "as soon as it spawns one." ADR 0001 already requires a durable pending row before spawning, and the host has a fault test that kills it after spawn but before the next ledger write. [INFERENCE] If the host first records the launch ID after spawn, reconciliation can find the unit by containment ID but cannot match it to the pane that never received its open reply. Put the launch ID in the pre-spawn pending row and extend the crash test to verify the reconciled result carries that ID. `openspec/changes/document-kumiko-direction/design.md:675–677`; `docs/adr/0001-desktop-and-child-execution-host.md:23–34`; `packages/host/lib/src/unit_manager.dart:194–206,231–241`; `packages/host/test/it/ledger_test.dart:129–146`.
- **D58 does not preserve a pin set after admission but before an on-time settlement.** The rule says the pin stops sleep. The commit-point rule says a withdrawal that loses to admission changes nothing, and the view unload rule does not recheck the pin. The new deadline test covers only a late answer. [INFERENCE] A user can pin a hidden project while its admitted shells are closing and still get an asleep row when the idle settlement arrives on time. Keep the admitted shell close, but leave the view loaded while pinned. Test the pin after admission and release settlement before the deadline. `openspec/changes/document-kumiko-direction/design.md:672,674–678`; `openspec/roadmap.md:22,40`.
- **Final loses keyboard focus when hiding or reopening Scratch's Files panel at desktop width.** Scratch's Hide panel button removes itself without moving focus to **Panel**. On reopen, the icon strip is hidden at 1440 px and up, and Scratch's Files tab has no handler matching the fallback lookup. [INFERENCE] Neither action leaves focus on the visible replacement. The Scratch smoke test checks markup and invokes the hidden strip's handler rather than using **Panel**. Give Scratch explicit focus targets and check both directions at wide and narrow widths in a browser. `design/ux-pass-2026-11/_src/final.html:75–88,379–390`; `design/ux-pass-2026-11/_src/smoke.mjs:1080–1087,1526–1530`.

### Suggestions

- Make Direction C's Needs you question text a button separate from the inline answer. The conversation list is now keyboard reachable, but the question's new route still sits on a clickable `div`, so Tab reaches the answer without reaching the action that opens the asking conversation. `design/ux-pass-2026-11/_src/c.html:69–80,93`.

## Verdict

Revise D58 to preserve launch identity across a host crash and honor a pin before the view unloads. Fix Final's Scratch panel focus. The settled change 11 Git indicators and M3 folder Start decisions remain unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a