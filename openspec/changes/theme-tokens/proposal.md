# Theme tokens

## Why

The existing desktop has no shared theme. M2 change 8 gives it the Lattice look and a contrast contract before the next seven workbench changes build on it ([roadmap](../../roadmap.md#now-m2---daily-driver-workbench-windows), [D61](../document-kumiko-direction/design.md#d61-every-part-of-the-ui-is-themable-lattice-is-the-default-theme)). A source check and contrast tests cover the contract; a `[user]` task records the Windows walk, and screenshots of the running window go to Itsaplan item 255 before the PR is called ready.

## What Changes

- Give the existing desktop one set of semantic tokens for surfaces, text, accent, status, ornament, typography, radius, spacing, terminal and diff colours. Move every current app widget to those tokens, including built-in control styling and the terminal adapter.
- Ship Lattice as the built-in dark theme: warm charcoal, hinoki accent, faint lattice ornament and serif titles. Use the palette, type and spacing from the [final mockup](../../../design/ux-pass-2026-11/final.html), not its sample data or frame geometry.
- Enforce at least 4.5:1 for theme-owned text against its rendered backgrounds and 3:1 for strong borders and focus rings. Check that widgets do not reintroduce raw style values outside the theme.
- Theme the terminal's default and ANSI colours without changing application-supplied colour semantics. Define diff foregrounds and backgrounds now; build the diff view in change 12.
- Record the contract in a theming ADR.

## Capabilities

### New Capabilities

- `desktop-appearance`: built-in appearance, the contrast contract, and theme-supplied colour roles used by desktop views.

### Modified Capabilities

None. Existing layout, session and terminal behavior remains in force.

## Impact

Desktop styling and local assets, the terminal renderer adapter, the Windows runner's native caption appearance, and desktop tests. No host protocol, store, layout format or session lifecycle changes. No custom title bar, theme picker, custom theme file format or OS appearance sync. Project surfaces, the mode switch, the right panel and all other changes 9–15 stay out of scope.

## Decision Making

DECISION_MAKING: important
Source: user, "decisions Specwright asks the owner (scope, design choices the mockups don't settle, the proposal, the build OK, the Windows walk) come back to me"

### S1: Theme the current workbench before changing the frame

- **Choice:** Apply D61 to every currently shipped desktop widget. Keep the existing frame and behavior; provide diff tokens but no diff view.
- **Rejected:** Deliver Lattice with the next frame, or style only the new frame and leave part of the current desktop on old defaults.
- **Reversal cost:** Medium; later views would inherit two styling paths.
- **Important:** Yes; changes what users see and binds the later workbench changes.
- **Chosen by:** user (D61, the M2 roadmap and item 255 dispatch).

### S2: Ship one built-in theme, not a settings feature

- **Choice:** A theme declares dark or light appearance; Lattice is the only theme shipped here. No new settings or persistence.
- **Rejected:** Add switching, operating-system preference matching or a custom-theme format in change 8.
- **Reversal cost:** Low; later work can choose among complete token sets without changing the existing contract.
- **Important:** Yes; bounds the user-visible settings scope.
- **Chosen by:** user (D61 and the M2 change 8 scope).
