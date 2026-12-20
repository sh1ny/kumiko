# Windows screenshots: transcript redesign (group 8)

Captured on Windows 11 from the group 8 code (D12, D13 and D14), with the Windows debug app running a temporary integration test through `flutter test -d windows`. The test was not committed. The workbench runs over the scripted host from the desktop widget tests (`test/support/fake_host.dart`), not over a host bundle. Each chat gets the same scripted turn as host events, using the fields each runtime's mapping sends:

- Claude Code (ACP): Read, Run and Write. The Run input has `command` and `description`; the Write has a diff and the input `path` and `content`. No `subjectInput`, so every entry shows.
- Codex: Run (`commandExecution`, `subjectInput: command`) and a Write file change with a diff and no input.
- OMP: Read, Run and Write, with `subjectInput` set to `path` or `command`. The Write's content is OMP's result text, as the OMP mapping sends it.

The scripted host also sets the states the bundled fixtures cannot produce: Kumiko tools unavailable with a reason, and incomplete delegated work with one subagent. The tool calls and their output are scripted, not a live model. The DEBUG ribbon comes from the debug build. The images were copied from the app's render layer.

Window sizes are 1266 × 713 and 3440 × 1369.

| Image | What it shows |
| --- | --- |
| `<runtime>-<size>-1-folded.png` | The end of the turn with every item folded. Prose sits at most 640 px wide in a centred 760 px column. Tool and thinking items share one raised surface. The agent's name row sits above its first block. The header is one row: mark, title, state chip, details line and the (i) button. |
| `<runtime>-<size>-2-run-open.png` | The Run item opened by a click. Its output is on the terminal surface. Under OMP and Codex the `command` entry is left out, because the open header shows the whole command, and `cwd` stays. Under Claude Code both entries stay. |
| `<runtime>-<size>-3-write-open.png` | The Write item opened. OMP shows its content once, with no `path` row. Claude Code keeps its `path` row, as the owner decided. Codex has no input part. |
| `<runtime>-<size>-4-details.png` | The details panel pinned by a click on the (i) button. It holds the full lines: adapter, Kumiko tools, delegated activity (OMP), Load and Resume, and for OMP the sentence that OMP settings decide when tools ask. Codex shows "No load or resume in 0.98.0" in its details line. |
| `omp-1266x713-5-warning.png` | An OMP pane that needs action. "Tools unavailable", "OMP may still be working" and "subagent activity unavailable" show in the warning colour. The details wrap onto a second line, and the tools notice under the header gives the full status and reason. |
| `claude-code-1266x713-6-scrolled-before-notice.png` | Scrolled up from the end, before the tools status changes. "Jump to latest" shows. |
| `claude-code-1266x713-7-scrolled-after-notice.png` | The same scroll position after Kumiko tools become unavailable. The notice appears under the header, and the transcript's top edge moves down with it. The rows keep their places relative to each other. |

`<runtime>` is `claude-code`, `codex` or `omp`; `<size>` is `1266x713` or `3440x1369`. There are 27 images.

The first captures showed the details button in the middle of the header row, because the title and the spacer split the free space between them. The header now keeps the button at the row's end, and the display test "the details button ends the header row at any width" checks this at both window sizes.

The images went to the coordinator for Itsaplan item 538 in a task note. The coordinator posts them on the item.

## Checks at this point

| Check | Revision | Result |
| --- | --- | --- |
| `mise run test:host` | `b3a85ef` plus the group 8 changes | Passed: 1596 tests, 32 skipped |
| `mise run check` (format, analyze, every fast suite) | `b3a85ef` plus the group 8 changes | Passed: desktop 783 tests |
