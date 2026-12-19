# Windows screenshots

Ormy attached four PNGs to Orca item 542 as one comment. They were taken from revision `309e168` with the Windows debug app, the test host, a temporary Git repository and two scripted chats. A throwaway integration test drove the app and captured its root repaint boundary at 1.5× scale, so there is no title bar or debug ribbon.

| Capture | Window | What it shows |
| --- | --- | --- |
| 01-1920 | 1920 × 900 | Projects at 272 px and Sessions at 340 px both sit beside the centre. |
| 02-1270x710 | 1270 × 710 | The owner's small window. Projects is 240 px, Sessions 292 px and the centre 738 px. No Sessions rail shows. |
| 03-1024-sessions-floating | 1024 × 640 | Sessions is on its rail. Opened from the rail, it floats over the centre, and the centre keeps its width. |
| 04-800-both-rails | 800 × 600 | Both panels are on their rails. The centre is 712 px, and the Sessions rail button has focus after the float closed. |

## Edge tip

Pre-ship review 5 found that the drag and keyboard tip from the approved drawing was missing. Round 5 added it, and three more captures were taken from the round 5 code at 1440 × 900 with the same setup. The harness now captures a repaint boundary around the whole app, so the tip, which paints in the app's overlay, is in the picture. That boundary also includes the debug ribbon.

| Capture | Window | What it shows |
| --- | --- | --- |
| 05-1440-sessions-max-tip | 1440 × 900 | Sessions dragged past its widest stops at 560 px, the most this window allows. The tip beside the pointer reads "560 px  max for this window". |
| 06-1440-release-to-collapse | 1440 × 900 | Projects dragged more than 64 px below its minimum. The edge and the tip turn red, and the tip reads "Release to collapse Projects". |
| 07-1440-keyboard-edge | 1440 × 900 | The Projects edge has keyboard focus. The tip reads "272 px  ← → 16 px · Home End · Enter resets". |
