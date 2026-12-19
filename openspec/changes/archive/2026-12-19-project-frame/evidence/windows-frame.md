# Windows project frame

The coordinator posted eight PNGs from revision `85bdcf984a` as a comment on owner item 536. The item has no web URL. The captures use the Windows debug app with a temporary Git repository, a linked checkout, a scripted chat and a real shell. The debug ribbon is not part of the release window.

| Capture | Comparison with the approved project surfaces and frame states |
| --- | --- |
| 01-open-chats | The linked checkout is selected. Sessions lists the open chat but not the terminal tab. |
| 02-folded | Folding the project hides its selected child without changing the header or chat. |
| 03-both-hidden | With both panels hidden the chat keeps its place and the restore controls remain visible. |
| 04-narrow | At 1024 × 640 the Sessions strip replaces the full panel. |
| 05-preview | The dialog shows the selected local base and the folder for the proposed branch. |
| 06-creation-recovery | A fixture ref lock makes Git fail. The dialog shows the path and diagnostic and allows correction. Nothing opened automatically. |
| 07-missing | Moving a saved folder leaves a missing row, Check again and disabled launch controls. |
| 08-restored | Restart restores the linked checkout and its tabs. The saved chat is not running. |

`mise run check` passed, including 628 desktop tests. `mise run test:host` passed with 1,424 tests and 31 skips. The Windows debug integration files, profile throughput run and title-bar Close tests passed. `mise run audit` and `openspec validate project-frame --strict` passed. The release was built and bundled separately for the owner walk.
