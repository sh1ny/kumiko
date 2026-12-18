# Windows evidence: project surfaces

## Checks (task 12.2)

| Check | Revision | Result |
| --- | --- | --- |
| `mise run check` | `fd0e2bb` | Passed: format, analyze, 545 desktop tests and the fast suites |
| `mise run check` (pre-commit hook) | `5f6d208` | Passed |
| `mise run test:host` | `fd0e2bb` | Passed: 1334 tests, 31 skipped |
| `mise run audit` | `fd0e2bb` | Passed: dependency audit and qualification record accepted |
| `openspec validate project-surfaces --strict` | `5f6d208` | Valid |
| `integration_test/workbench_reopen_test.dart` on Windows, release host bundle | `fd0e2bb` with the reworked file | 3 of 3 passed, including *Reopen with tabs in several surfaces* and *Quit and reopen* |

`5f6d208` changes only the folder status word and the collapsed sidebar mark on the desktop. It touches no host, protocol or reopen code.

## Screenshots (task 12.3)

Captured on Windows 11 from the running app: a debug build run through `flutter test -d windows`, against the bundled test host with a scripted agent, at `5f6d208`. A PrintWindow call captured each window state. The DEBUG ribbon in the top right comes from the debug build.

| Image | What it shows |
| --- | --- |
| `01-upgrade-notice.png` | A real upgrade of a v7 profile whose one tab held panes of alpha and bravo: "Your tabs now belong to their folders. 1 tab was split between folders. Nothing was closed." |
| `02-empty-folder.png` | charlie selected with no tabs: the empty state |
| `03-scratch-tabs.png` | Scratch with its own two shell tabs |
| `04-alpha-permission.png` | A chat in alpha waiting for a permission reply |
| `05-alpha-working-stop.png` | The agent at work: Stop in the chat box, "Running" on alpha's entry |
| `06-bravo-selected-alpha-status.png` | bravo selected with its own tab; alpha's entry shows "Waiting for approval" |
| `07-collapsed-approval.png` | Collapsed sidebar: a hand under the chevron, tooltip "Expand sidebar. A chat is waiting for approval." |
| `08-close-warning.png` | Closing a working chat's tab: the warning names the chat and its folder, "in alpha" |
| `09-exit-dialog.png` | Quitting from bravo: the dialog lists alpha's two chats, each "In alpha", each with Stop |

### Next to the approved drawings

| Pair | Differences |
| --- | --- |
| Upgrade notice and `project-surfaces.html#s=moved` | The build names folders where the drawing names projects, which arrive in a later part. Same banner with OK. |
| Empty folder and `#s=empty` | The build says "No tab is open." with New terminal. The drawing says "Nothing open here yet." with New terminal and New agent chat, under a breadcrumb bar and next to a Sessions panel. Neither of those is part 1. |
| Scratch and `final.html` | The build lists Scratch at the top of the sidebar. The drawing lists it under "Outside projects" with a path header and a notes panel (later parts). |
| Stop in the chat box and `#s=frame` | Stop shows while the agent works. The build places it after Send, outside the text field. The drawing places it before Send, inside the composer frame. The button predates this change and was left as is. |
| Folder status and the approved status drawing | Same hand with "Waiting for approval" and same outlined play with "Running". The build also shows the existing line "alpha's panes must be closed first." and a remove icon on each folder. |
| Collapsed sidebar and the approved collapsed drawing | Same hand under the chevron and same tooltip text. The build's strip is a little wider, and its tooltip opens below the control. |

The close warning and the exit dialog have no drawing.

The exit dialog lists only the chats because the alpha and Scratch shells were idle at a prompt, and the dialog does not list an idle shell.

Before the final captures, two things changed to match the approved status drawings (`5f6d208`). The working status reads "Running" instead of "Working". The collapsed control shows the hand mark instead of a number badge.

### Handed over

The images went to the coordinator for Itsaplan item 507 on 2026-12-18 at 00:45 UTC, in a task note, and again in the final report. The coordinator posts them on the item.
