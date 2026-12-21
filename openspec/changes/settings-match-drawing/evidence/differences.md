# Windows Settings comparison

These pairs are pending review on Itsaplan 588. No outstanding item below is marked accepted.

| Pair | Reference crop, pixels (left, top, right, bottom) | Native runner outer bounds (x, y, width, height) | Pair size | State |
|---|---|---|---|---|
| [s2](s2-side-by-side.png) | `c1a7ab1` `s2.png`, `36,178,1136,838` | `10,10,1100,660` | 2200 × 660 | Overview at scroll top; hovered `claude-opus-long`. |
| [s5](s5-side-by-side.png) | `c1a7ab1` `s5.png`, `36,157,856,587` | `10,10,820,430` | 1640 × 430 | Codex editor open at scroll top. |

Both right panels are from the native Flutter runner, Lattice, at 96 DPI (100%; `GetDpiForWindow`), with no debug ribbon. A disposable entry point supplied an isolated in-memory host snapshot with a selected project, all three defaults, negotiated Codex without model reports, global Accept edits, Claude opus/high/Ask and edited OMP at medium/Full access. A Flutter pointer event put the Claude row in its hover state. The pairs were composed without resampling or retouching. The separate Windows close regression used the real test host.

The recapture corrects the caption gear and glyph scale, Agents selection, Close and breadcrumb sizing, provider spacing, padded runtime rows, badges beside Start, action and Add profile sizing, footer spacing, short effort and permissions selectors, and the editor's control density and subdued outlines. In s2 all OMP actions are on the same line, and in s5 the six controls and the inherited permissions label are fully visible.

| Remaining difference | Reason |
|---|---|
| Extra Minimize and Maximize/Restore on s5 | The approved Windows caption keeps three working window controls in Settings, including in the short editor. |
| s2 Codex card and row show effective permissions; s5 shows a blank editable Model, medium effort and inherited Accept edits | Codex was negotiated in the approved comparison state. D4 reports what the connected runtime actually applies; D5 uses a free-text Model without reported choices. The reference predates negotiation. |
| Permissions is wider than Reasoning effort in s5 | The current inherited label includes both “Follow all agents” and the actual level. It fits on one line without stretching to the Command width. |
| Environment and the locked default checkbox are visible in s5 | They are live form controls retained by D5, below the six reference fields. The negotiated editor doesn't need the reference's unavailable-Codex explanation. |
| Thin, light left seam and edge fragments in right panels | Background capture includes the Win32 outer frame; the artifact is left unretouched. A foreground comparison is needed to tell whether those pixels are capture-only. |

Still open: supplementary open-picker, scrolled editor, unnegotiated Codex and recovery captures; real cross-display DPI move, pointer drag, native context-menu appearance, Snap Layouts, and window button hover/pressed/focus. Background Orca drag refused without sending input. No foreground input was used. The automated Windows close regression covers acknowledged caption hits, frame transitions, pending-permission close, and close without a picker, not the remaining visual checks or owner dispositions.
