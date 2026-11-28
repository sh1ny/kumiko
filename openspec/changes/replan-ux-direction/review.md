# Review

## Metadata

- Round: 35
- Prior round: Round 34, REVISE
- Reviewed: `replan-ux-direction` on `feat/replan-ux-direction`, revision `940307b`. Static review of the plan, parked specs, mockup sources, and built pages. The 152 passing smoke checks were reported, not rerun.

## Findings

**Round 34 follow-up**

- **Resolved: checkout tab-strip and panel-tab offsets.** `SCROLL_MEM` retains the tab strip's offset by checkout and the right panel's offset by checkout and panel tab. The regression check covers leaving and returning to a checkout, and switching between Changes and Files. The earlier drawer check still covers switching between agent chats. `design/ux-pass-2026-11/_src/kit.js:595,642,653–665`; `design/ux-pass-2026-11/_src/smoke.mjs:1197–1204,1223–1231`.
- **Resolved: the Git checkout chooser preserves apostrophes.** Start reads the title from the item record. Neither checkout button embeds the title, and `startIn()` reads it before closing the dialog. The regression covers a local task started in the main checkout and a GitHub issue started in a new worktree. The separate folder Start and Resume check remains. `design/ux-pass-2026-11/_src/final.html:183–213`; `design/ux-pass-2026-11/_src/smoke.mjs:1189–1195,1211–1221`.
- **Resolved: change 8 carries forward sidebar collapse.** The acceptance checks now cover hiding either sidebar or both, and preserving the left sidebar's collapsed state on reopen. `openspec/roadmap.md:39`; `openspec/specs/workbench-layout/spec.md:45–54`.
- **Still resolved: first-launch Tasks and multi-project wording.** Empty Scratch makes no GitHub sync claim and has no Refresh or GitHub query field. The Planning footer says “several projects,” and the parked scenarios distinguish GitHub records from local tasks owned by the selected plan. `design/ux-pass-2026-11/final.html:922–933,1367`; `design/ux-pass-2026-11/_src/smoke.mjs:426–431`; `openspec/changes/document-kumiko-direction/specs/workbench-layout/spec.md:125–131`.

### Critical (blocking)

None.

### Moderate

- **Switching to Agents can overwrite a project's saved scroll position.** [INFERENCE] Agents renders the same `.tabstrip` class as Projects, but the scroll key uses only `S.co`. Opening an agent chat leaves `S.co` unchanged, so its strip reads the project's offset and writes back its own, which may have been clamped to zero. Agent profiles also share a scroll key across agents because `.rp-plain` uses the project checkout and panel tab. Key these controls by what they display. Add a Projects → agent chat → Projects round trip and a switch between agent profiles. `design/ux-pass-2026-11/_src/kit.js:440–446,642,653–665`; `design/ux-pass-2026-11/_src/final.html:149–164,369–372,385–386`.
- **Restoring focus can undo scroll restoration in a browser.** [INFERENCE] Focus a tab, scroll it out of view, then let a background wake finish. `K.paint()` restores the strip offset and then calls `.focus()` on the replacement tab without `preventScroll`, so the browser can bring that tab back into view. Use `preventScroll` when restoring focus after a repaint. The stub's `.focus()` only changes `activeElement`, so the passing smoke checks do not cover this. `design/ux-pass-2026-11/_src/kit.js:645–665,685–686`; `design/ux-pass-2026-11/_src/final.html:169–175`; `design/ux-pass-2026-11/_src/smoke.mjs:26–27,45–47`.
- **A GitHub title ending in a backslash can stop Start before the chooser opens.** [INFERENCE] The GitHub row still embeds the title in a single-quoted inline JavaScript argument. HTML escaping does not escape backslashes, so a trailing backslash escapes the closing quote and the handler fails to parse before `K.startTask()` can look up the record. Pass only the item key from the row, as local tasks do. `design/ux-pass-2026-11/_src/kit.js:47,566–569`; `design/ux-pass-2026-11/_src/final.html:128,183–185`; `design/ux-pass-2026-11/final.html:943`.

### Suggestions

- Add `SCROLL_MEM` to the design's state and ownership table. Record the page-load lifetime and which view owns each key so the next change does not couple unrelated controls again. `openspec/changes/replan-ux-direction/design.md:210–221`; `design/ux-pass-2026-11/_src/kit.js:642`.

## Verdict

FULL and `skip_specs: true` remain appropriate. Revise the mockup's scroll and GitHub Start handling. Keep the owner's change 11 and M3 decisions unchanged.

VERDICT: REVISE  
CHANGES_APPLIED: n/a