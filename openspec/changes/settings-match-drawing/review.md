# Design Review: settings-match-drawing (Round 2, FULL)

VERDICT: APPROVE_WITH_CHANGES
CHANGES_APPLIED: yes

## Scope

This round re-checks only round 1's Required Change C-1. It is not a new general review. I read:

- `review.md` (round 1), to get C-1 and the six non-blocking findings.
- `design.md`: D4 (line 85) and the Decision summary (lines 100-110).
- `specs/settings-window/spec.md`: the "Drawn overview with negotiated Codex" scenario (lines 72-77).
- The sources the corrected text depends on:
  - `packages/desktop/lib/src/settings/agents_settings.dart:541-571`
  - `packages/host_protocol/lib/src/messages.dart:2001-2015`
  - `design/profile-settings/index.html:210-211`

The controller told me `proposal.md` and `specs/desktop-appearance/spec.md` are unchanged, so I did not review them again. The controller had already confirmed the cited sources are tracked files, so I did not re-run `git ls-files`. I had no shell. There is no test map.

## C-1 re-check

**Required change:** D4 shows the Claude program for every Claude Code row, built-in or custom, and never the adapter's Node executable. Other kinds show the runtime command name on built-ins and the final path component of `executable` on custom rows. The scenario's custom `claude-opus-long` row shows `claude`.

| Part of C-1 | Where it now appears | Result |
|---|---|---|
| Every Claude Code row shows the final path component of the Claude program, never Node | D4, line 85: "For every Claude Code row show the final path component of the Claude program, never the adapter's Node executable." | Applied |
| Built-in uses `program`; custom uses its own `CLAUDE_CODE_EXECUTABLE` entry; otherwise `claude` | D4, line 85. It also says "Do not read the process environment," which is correct, because the value must come from the stored profile. | Applied |
| Copies carry the override in their environment | D4 cites `agents_settings.dart:564-570` and `messages.dart:2009-2015`. I checked both. `_ProfileDraft.env` returns `launchEnv(profile!)` for copies (`:564-565`), and `launchEnv` adds `claudeProgramEnvKey: profile.program!` when `program` is set (`messages.dart:2013-2015`). `command` still returns `executable` for non-built-ins (`:569-570`). So the env entry is the right source, and if `program` was null the fallback `claude` applies. | Applied, citations correct |
| Other kinds: built-in shows runtime command name, custom shows final path component of `executable` | D4, line 85 | Applied |
| The full command stays available and is never saved in short form | D4, line 85. This matches C2 and the requirement text "Shortening a command for display SHALL NOT change launch data." | Kept |
| Rejected alternative | D4 rejects parsing arguments to find the program, because that could show a wrapper or an argument. The Decision summary row D4 now reads "Current list snapshot and Claude program, including copies / Stored projection or adapter name." | Applied |
| Scenario extended | `settings-window` delta, line 75: "the copied `claude-opus-long` row shows `claude` rather than the adapter's Node executable, with `opus`, `high` and `Ask`" | Applied |
| Matches the drawing | `index.html:210-211`: both the default and `claude-opus-long` rows show `<span class="exe">claude</span>` | Matches |

C-1 is fully applied. Because the fix follows a stated rule, the s2 command comparison no longer needs a departure during apply. The D1 and Risks rule is satisfied for this element.

## Builder follow-ups (non-blocking, carried from round 1)

None of these are required changes.

- **M-1:** Opening Settings changes the workbench height. Three things cause it: the 24 px footer replaces `_StatusBar`, the footer is hidden in short editors, and Windows reclaims the caption. Each one resizes every visible terminal. Keep the workbench's constraints fixed while Settings is open, and add a test that opening and closing Settings sends no terminal resize (`workbench_page.dart:520-626`, `win32_window.cpp:180-188`).
- **M-2:** The drawing's serif headings use weight 400, but only Shippori Mincho 600 and 700 are bundled. Either get owner acceptance on item 588 to cover 600, or bundle the Regular weight.
- **M-3:** Add three entries to `## Carried constraints`, each with exactly one destination:
  1. The Settings menu is not the future workbench mode switch.
  2. Don't turn the picker-bound form's return into a general list selection.
  3. Row summaries are projected from the live snapshot and never stored with the profile.
- **S-1:** Put D3's 500 px height threshold for the "short editor" into the modified requirement text, so it can be tested beyond the single 820 × 430 scenario.
- **S-2:** Below 720 px, choose either the caption hamburger or the existing section menu (`settings_overlay.dart:155-184`), not both.
- **S-3:** D2's "Reset on a new Flutter session" needs a detection method. For example, a startup `setSettingsFrame(false, 0)` would handle a hot restart resetting the revision counter. This only matters in debug builds.

## Required Changes

None. C-1 is fully applied. The verdict stays APPROVE_WITH_CHANGES only because the round 1 follow-ups above are still open, and they are for the builder to handle.