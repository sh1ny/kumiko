# Pointer targets and keyboard focus

A text field drops focus when the mouse goes down outside it. Pre-ship reviews 9 and 10 each found a panel control that took focus from a chat composer this way. The owner asked for one fix of the cause and a test for every pointer target the change adds or changes.

## The fix

`keepsTextFocus` in `packages/desktop/lib/src/panel_edge.dart` wraps a target in a `TapRegion` of the text fields' default group (`EditableText`). A press on it then counts as inside the composer, so the composer keeps focus until the target's own action moves it. Every target below goes through it:

- the edges, inline and floating (`PanelEdge`);
- the Projects rail (the collapsed or narrow `ProjectSidebar`), and the Sessions rail strip;
- the floating panel as a whole: its items, fold toggles, collapse button and edge;
- the Sessions panel's hide button, and the Panel button that shows Sessions again.

The beside Projects panel is not wrapped: its items predate this change and keep their behaviour.

Round 9 recorded focus at pointer down inside `PanelEdge`. This wrapper replaces that code.

## Targets, focus rule and test

Each test is a case in the group "a press on a panel target and a typing composer" in `packages/desktop/test/project_frame_test.dart`. It focuses a chat composer, types into it, then clicks with the mouse, with a frame between pointer down and up. Afterwards it checks where focus is and that the typed text is still exactly what was typed. Where the composer keeps focus, it then types again and checks the new text arrives.

| Target | Focus afterwards (source) | Test case |
| --- | --- | --- |
| Projects edge, drag | composer (D8) | drag the Projects edge |
| Sessions edge, drag | composer (D8) | drag the Sessions edge |
| Sessions edge, double-click reset | composer (unchanged) | double-click the Sessions edge |
| Floating Sessions edge, drag | composer (D8) | drag the floating Sessions panel's edge |
| Projects rail button, float | composer (spec: opening leaves the centre's focus) | the Projects rail button floats Projects |
| Projects rail button, expand | composer (unchanged) | the Projects rail button expands a collapsed sidebar |
| Sessions rail button, float | composer (spec: opening leaves the centre's focus) | the Sessions rail button floats Sessions |
| Sessions rail button, float open | Sessions rail button (spec: dismissal) | the Sessions rail button again closes the float |
| Fold toggle in the floating Projects panel | composer (not a choice; the float stays open) | a fold toggle in the floating Projects panel |
| Collapse button in the floating Projects panel | Projects rail button (spec: dismissal) | the floating Projects panel's collapse button |
| Folder in the floating Projects panel | the chosen folder's centre (spec: choice) | a folder chosen in the floating Projects panel |
| Chat in the floating Sessions panel | the chosen chat's composer (spec: choice) | the chat chosen in the floating Sessions panel |
| Press on empty centre space outside the float | composer, where the user last put focus (spec: centre click) | a press in the centre outside the float |
| Sessions hide button | composer (unchanged) | the Sessions panel's hide button |
| Panel button that shows Sessions | composer (unchanged) | the Panel button that shows Sessions again |

H10 to H13 cover centre clicks on a tab, on the focused terminal, and on empty space after focus moved into the float or to another control. C8 also drags the Projects edge from a typing composer, with a release and with Escape. C9 drags the Projects edge while Sessions floats and widens the window until the float closes: focus stays on the edge, so Escape still cancels the drag and nothing is saved.

Against the round 9 code, 13 of the 15 cases failed. The two edge drags passed because of round 9's pointer-down fix, which this wrapper replaces.
