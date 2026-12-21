# Windows Settings comparison

Owner walk on Itsaplan 588: **Passed**. The owner explicitly accepted the four differences listed below. After a Claude visual review found additional styling differences, the owner requested corrections and new captures, not another walk. The owner approved the updated captures on Itsaplan 588: “OK, open the PR.” No second walk was requested.

| Pair | Reference crop, pixels (left, top, right, bottom) | Native runner outer bounds (x, y, width, height) | Pair size | State |
|---|---|---|---|---|
| [s2](s2-side-by-side.png) | `c1a7ab1` `s2.png`, `36,178,1136,838` | `10,10,1100,660` | 2200 × 660 | Overview at scroll top; hovered `claude-opus-long`. |
| [s5](s5-side-by-side.png) | `c1a7ab1` `s5.png`, `36,157,856,587` | `10,10,820,430` | 1640 × 430 | Codex editor open at scroll top. |

Both right panels are from the native Flutter runner, Lattice, at 96 DPI (100%; `GetDpiForWindow`), with no debug ribbon. A disposable entry point supplied an isolated in-memory host snapshot with a selected project, all three defaults, negotiated Codex without model reports, global Accept edits, Claude opus/high/Ask and edited OMP at medium/Full access. A Flutter pointer event put the Claude row in its hover state. The pairs were composed without resampling or retouching. The separate Windows close regression used the real test host.

The recapture corrects the caption gear and glyph scale, Agents selection, Close and breadcrumb sizing, provider spacing, padded runtime rows, badges beside Start, action and Add profile sizing, footer spacing, short effort and permissions selectors, and the editor's control density and subdued outlines. In s2 all OMP actions are on the same line, and in s5 the six controls and the inherited permissions label are fully visible.

The previous right-edge fragments and s5 strip were unpainted Windows non-client pixels, not a Flutter scrollbar or hidden content overflow. The restored client now covers the entire HWND; a native regression checks full client coverage and that left, right, bottom and corner resize hits still work. At the reference width, a widget regression checks equal 26 px content insets and that Remove stays inside the hovered row. The new captures have clean opaque edges and regular editor labels with smaller, untracked monospace input.

The Claude recheck verified the compact permissions selector, overview spacing and Back/Esc treatment, the short editable Model, and the editor's carets and control sizing. It returned **REVISE** only for regular-weight s2 outcomes and summary values. The last s2 capture incorporates that correction: values now use medium weight without changing their colours. No further automated visual round was run. The s5 capture is unchanged from the recheck.

| Difference | Reason | Owner disposition on 588 |
|---|---|---|
| Extra Minimize and Maximize/Restore on s5 | The approved Windows caption keeps three working window controls in Settings, including in the short editor. | “Accept” |
| s2 Codex card and row show effective permissions; s5 shows a blank editable Model, medium effort and inherited Accept edits | Codex was negotiated in the approved comparison state. D4 reports what the connected runtime actually applies; D5 uses a free-text Model without reported choices. The reference predates negotiation. | “Accept” |
| Permissions is wider than Reasoning effort in s5 | The current inherited label includes both “Follow all agents” and the actual level. It fits on one line without stretching to the Command width. | “Accept” |
| Environment and the locked default checkbox are visible in s5 | They are live form controls retained by D5, below the six reference fields. The negotiated editor doesn't need the reference's unavailable-Codex explanation. | “Accept” |

## Windows caption interaction

After the owner granted foreground permission on item 588, the isolated native test-host fixture accepted a real mouse drag on the caption. The window moved from `(140,94)` to `(-1300,494)` on the other display. `GetDpiForWindow` returned 96 before and after: cross-display drag is verified, a live change between unequal DPI scales is not.

- [Right-click system menu](caption-native-menu.png): normal Windows menu with Restore disabled while restored, and Move, Size, Minimize, Maximize and Close available.
- [Snap Layouts and hover](caption-snap-hover.png): Windows displayed its Snap Layouts chooser on the drawn Maximize button; Maximize visibly highlighted. No snap layout was selected.
- [Pressed Maximize](caption-max-pressed.png): the drawn button rendered its pressed fill. The pointer was moved off the control before release. The pointer was restored and the isolated fixture closed.

The interaction images predate the final restored-edge painting correction. Native hit tests were run again after the correction.

## Supplementary states

- [Permissions picker](s2-picker.png): all four values, selected Accept edits, OMP substitution and the Full access warning.
- [Scrolled editor](s5-scroll.png): Environment, locked default checkbox, Copy as new profile, Cancel and Save.
- [Without negotiated Codex settings](s5-unavailable.png): disabled selectors and the config explanation.
- [Host recovery](s5-recovery.png): disconnect and Restart host remain visible in the short editor.

Still open: a live move between unequal DPI scales and foreground keyboard-focus imagery. Both monitors available for the pointer walk reported 96 DPI. The six final Settings captures were made in the background without foreground input. `mise run check` passed including 998 desktop tests; all three real Windows close tests passed, including frame transitions and pending-permission close; strict OpenSpec validation passed. The owner walk is recorded above.

Native caption transitions can still resize terminals behind Settings. Claude confirmed this as the existing non-blocking P2 and design follow-up M-1. Fixing it requires separately deciding how real window resizes should reach hidden terminals. The lifecycle fix keeps the existing Flutter top-level dispatch and does not change window geometry.
