[Agents overview](agents-overview-side-by-side.png) · [Codex editor](codex-editor-side-by-side.png) · [Codex editor, scrolled](codex-fields-side-by-side.png)

# Codex Settings visual comparison (Itsaplan 583)

Left: the approved item 569 Settings drawing, `design/profile-settings/index.html` at `c1a7ab1`, using the corresponding committed `screens/s2.png` and `screens/s5.png`. Right: the running Windows Kumiko Settings page, fresh isolated profile, actual detected providers. No resampling: only the reference window and the matching native visible frame are cropped; the invisible Windows resize border is removed. Native debug capture (red DEBUG ribbon); the release bundle will not have the ribbon. No product changes in this comparison.

## Agents overview — 1100 × 660

Image: `agents-overview-side-by-side.png`.

- Caption: planned hamburger, “Kumiko — Settings,” and a highlighted gear in the title strip; built app icon, “Kumiko,” and no title-strip gear. Both have window controls; native glyphs and placement differ. Drawing is rounded; built frame appears square.
- Navigation: built “Settings” is in a separate full-width taller top row. “Back to workbench” and its separate X appear there; planned top-right outlined Close and bottom-left “← Back to workbench” / “Esc” are absent. Built sidebar is narrower (176 vs. 210 px); selection is full-width rectangular without the planned orange accent line. Planned content heading “Agents” is absent from the built main pane.
- Global permissions: planned inset rounded card with bold title, an outlined selector, explanation, and per-provider summaries. Built flat row uses a plain right-aligned dropdown, divider below, and no explanation or consolidated provider summary. The selected value is matched: Accept edits. The planned Codex own-config note is intentionally obsolete after this change.
- Profiles: planned “Runtime profiles” heading, compact horizontal profile rows, right-aligned default labels and badges, and outlined Start; built heading is absent, provider headings are larger serif, and rows use three separate text lines with “(default)” inline. Built actions are flat and nearer the left rather than tucked at the right. “Copy” reads “Copy as new profile.” Built per-provider Add links are extra; its global Add button is larger and lower.
- Profile summary: mockup shows a short inline command and Model / Effort / Permissions summary; built shows absolute launch paths (Claude shows Node), and a permissions line only. Codex now reads “Accept edits (all-agents level)” instead of “from your Codex config.” No Model or Effort appears in the built list row.
- Fixture differences: both use the three detected providers and global Accept edits. The fresh built profile has no `claude-opus-long` sample or edited OMP row; the drawing therefore has an extra custom row with Set default/Remove and a changed OMP badge/Reset. Those fixture-only controls are not evidence of missing behavior.
- Typography/spacing/colors: building uses larger, looser text and row spacing; nearly uniform dark surfaces replace the card/row tints and amber badges. Left and top insets, line separators and section spacing differ. Built status bar adds the Scratch path, host version and gear, with protocol text centered instead of grouped at bottom left.

## Codex editor — 820 × 430

Images: `codex-editor-side-by-side.png` (initial state) and `codex-fields-side-by-side.png` (same window, scrolled to reveal fields).

- Same caption and navigation changes as overview. The draft's smaller editor mockup has no footer; the build retains the status bar (path, protocol, gear), leaving less space in the form. Built “Runtime profile” replaces “Agents › Codex”; the form's dedicated Close is absent.
- Form geometry: planned side-by-side labels and short controls all fit without scrolling. Built full-width vertically stacked fields have taller borders and floating labels; the start view at 820×430 does not show Model, Reasoning effort or Permissions. The second image reveals them at the same size, not by resizing or scaling the frame.
- Form order: built adds a read-only Runtime kind selector above Name. Command uses the detected absolute path instead of `codex`. Built shows “Detected arguments (read-only): app-server,” then Arguments and Environment before the three settings; the mockup shows Arguments after Permissions and no Environment. The mockup's “None” argument text is replaced by the built field label “Arguments (after detected arguments).” Built Environment shows “Environment, NAME=value per line.”
- Model: planned short disabled selector labelled “From your Codex config”; built blank editable text field labelled “Model,” not a model picker. Reasoning effort: planned short disabled selector with the same config text; built active dropdown with lower-case “medium.” Permissions: planned short disabled selector with the same config text; built active dropdown reading “Follow all agents (Accept edits).” The old “Kumiko does not set these … yet” helper text is intentionally removed.
- Actions: mockup shows no default checkbox or Save/Cancel row in this inactive state. Built shows checked, disabled “Make it the default” for this default built-in plus “Copy as new profile,” “Cancel,” and amber “Save” at the bottom of the scroll area.
- Typography/spacing/colors: built form dropdown values are larger serif; default mockup values and left labels are small sans-serif. Built inputs have brighter outlines, the active controls span the pane, and spacing and vertical alignment differ. Font rasterization differences between browser and native rendering are not treated as defects.

Intentional changes: the Codex fields are editable and show this session's selected/default profile values; negotiated effective permissions appear in the overview. The layout, wording and styling differences above are available for the owner to accept or send back for revision. No visual conformity is claimed.
