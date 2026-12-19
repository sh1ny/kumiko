# Windows screenshots

Ormy attached four PNGs to Orca item 542 as one comment. They were taken from revision `309e168` with the Windows debug app, the test host, a temporary Git repository and two scripted chats. A throwaway integration test drove the app and captured its root repaint boundary at 1.5× scale, so there is no title bar or debug ribbon.

| Capture | Window | What it shows |
| --- | --- | --- |
| 01-1920 | 1920 × 900 | Projects at 272 px and Sessions at 340 px both sit beside the centre. |
| 02-1270x710 | 1270 × 710 | The owner's small window. Projects is 240 px, Sessions 292 px and the centre 738 px. No Sessions rail shows. |
| 03-1024-sessions-floating | 1024 × 640 | Sessions is on its rail. Opened from the rail, it floats over the centre, and the centre keeps its width. |
| 04-800-both-rails | 800 × 600 | Both panels are on their rails. The centre is 712 px, and the Sessions rail button has focus after the float closed. |
