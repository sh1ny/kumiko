# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Workbench, Settings, Lattice and a Windows frame controller share one window. |
| T2 State | Yes | Normal, switching, shared and native-only failure states. No new durable state. |
| T3 Concurrency | Yes | Caption replies can race navigation and resize. A host restart can interrupt an editor. |
| T4 Boundaries | Yes | Flutter to Windows runner messages and Windows non-client input. |
| T5 Volume | No | The profile limits in `openspec/architecture.md:251` stay in force. No new history. |
| T6 Risk | Yes | Mistaking native Close for Settings Close could bypass quit handling. Recreating the form could lose edits. |

TIER: FULL

## Context

See `proposal.md` for scope. The owner approved the four differences in D1 on Itsaplan 588. The comparisons in `openspec/changes/archive/2026-12-20-codex-session-speed/evidence/settings-fidelity/differences.md:5-27` describe the old build, not the target.

Paths below `lib`, `test`, `integration_test` and `windows` in this design are relative to `packages/desktop/`.

- `lib/src/workbench_page.dart:261-285,330-335,602-626` owns the destination, focus return and result. The ordinary status bar sits outside the overlay. It includes a path, version, restart, gear and unresolved cleanup access at `:878-896,920-1001`.
- `lib/src/settings/settings_overlay.dart:50-97,107-134,184-211` owns the section, keyboard scope and leave checks. `lib/src/layout_geometry.dart:37-41` sets the current breakpoint, sidebar and form widths.
- `lib/src/settings/agents_settings.dart:76-140,160-189,201-252` handles linked drafts, discard, picker completion, mutation errors and unavailable lists. The picker opens a kind-bound form in `lib/src/agent/runtime_profiles_dialog.dart:196-201,218-224`. Do not turn that return into a general list selection.
- `lib/src/settings/agents_settings.dart:316-343,380-436` combines the level, runtime status, negotiation, default, managed arguments and action eligibility. `:548-571,594-647,718-758,821-841,938-1010,1039-1077` separates base and editable launch data, uses the Claude program field, tracks an attempt and host generation, and selects reported models or free text. `openspec/specs/codex-sessions/spec.md:295-305` governs Codex now, rather than the pre-negotiation text at `openspec/architecture.md:138`.
- `lib/src/theme/lattice.dart:3-47` and `pubspec.yaml:44-65` supply the palette and offline faces. `lib/src/theme/theme_contrast.dart:12-59` checks rendered role pairs. `lib/src/theme/windows_caption.dart:6-30` sends startup colours. `windows/runner/flutter_window.cpp:111-138,148-194` registers the child, handles appearance calls and guards WM_CLOSE. `windows/runner/win32_window.cpp:118-124,170-190,211-224` creates an overlapped window, resizes the Flutter child and handles DPI changes.
- Product direction: preserve native setup, expose supported controls and use Lattice (D14, D20, D61, `openspec/changes/document-kumiko-direction/design.md:172-176,240-245,704-710`). The parked workbench frame requirement (`specs/workbench-layout/spec.md:9-14` there, D59) concerns the workbench, not another Settings section.

## Decisions

### D1: Match the two approved windows

- **Choice:** `design/profile-settings/index.html` at `c1a7ab1`, CSS lines 6-142, s2 lines 187-236 and s5 lines 319-343, is binding. Use its window interiors and the corresponding `screens/s2.png` and `screens/s5.png`. Exclude the HTML presentation page and notes outside the window. Item 588 approved these differences:
  1. One drawn Windows caption with Kumiko’s window controls at both sizes, including s5’s omitted buttons. Windows owns system commands, resize borders and DPI metrics. Linux/macOS keep native chrome and put the tools inside.
  2. At s5 omit the routine footer and Back link, but keep loss, restart and cleanup access when needed.
  3. Use bundled Shippori Mincho for serif headings and preserve contrast, including the stronger Lattice outline and legible disabled text.
  4. Use short row commands but full editable commands in the form. Keep current negotiated controls and extra fields and actions below the drawn fields. The old Codex note and disabled settings apply only without negotiation. Never show the drawing's future-change annotation.
- **Rejected:** A visual pass limited to the form would leave the overview differences. Accepting any similar existing control would leave the same drift unmeasured.
- **Reversal cost:** medium
- **Important:** yes, changes what users see.
- **Chosen by:** user

#### Drawing checklist and acceptance evidence

All sizes are logical pixels at normal scale. Check every row on the planned-left, built-right pair named in column one, including text and alignment. Test geometry in Flutter as well as visually except for OS metrics, which need a running Windows window. Use the same theme roles for open menus, errors and additional fields. Do not copy raw values into widgets or the runner.

| Pair and element | Target and check |
|---|---|
| Both, window | At 100% Windows scale match the visible outer frame, 1100 × 660 and 820 × 430. Base `#16130F`, hairline `#2E2820`, 8 radius subject to OS corners. Compare full windows, including caption and bottom edge. |
| Both, title | 32 high target, subtle bottom rule, inset 12, hamburger, gap 8, `Kumiko — Settings` in 13 sans, selected 28 × 24 gear in amber with radius 6, then drawn Windows controls. Check hover, pressed, focus, command routing, drag space and no duplicate strip. |
| Both, navigation | Sidebar 210 at s2, 150 at s5, right rule, padding 14 vertical and 8 horizontal. Settings 18 serif with 8 side inset and 12 below. Agents 13 sans in a rounded selected row, padding 6 by 10, left accent 2. Only s2 shows `← Back to workbench` and right-aligned `Esc` in muted 12 at bottom. |
| Both, content | Padding 18 vertical and 26 horizontal. Top row with 12 below. At left s2 has Agents in 20 serif, s5 muted `Agents ›` and medium `Codex` in 13 sans. At right `✕ Close` in secondary 12, strong 1 outline, padding 3 by 10. Compare baselines, width and gaps. |
| Both, type and colour | Inter sans, JetBrains Mono for commands and input, serif only for the two headings. Sans line height 1.45. Primary `#EDE6DA`, secondary `#CFC6B8`, muted `#A89F90`, accent `#E2B26C`, on accent `#1A140C`, error `#E8907A`. Strong `#8F806E` rather than CSS `#7D705F` for contrast. Controls radius 6 unless specified. Check role, face, size and weight, not browser glyph rasterization. |
| s2, permissions | Raised `#1D1914`, subtle border, radius 10, padding 12 by 14 and 14 below. `Permissions for all agents` 14/600 opposite a compact selector with down caret. Check exact explanation in the delta at 12 muted, gap 4. After 8, Claude Code, OMP, Codex in that order, gap 16, 12 secondary with medium primary outcomes. Compare the open picker separately for four levels, selected check, substitutions and warning colour. |
| s2, groups | `Runtime profiles` 14/600, margins 6 and 4. Claude Code, Codex, OMP separated by subtle top rules. Padding 8 above and 4 below, provider 13/600 opposite `default: <name>` muted 12. Check all three and the missing-default variant. |
| s2, rows | Padding 5 by 8, gap 8. Name 13, short mono command 12 muted after 6. Below, muted 12 labels with secondary medium values and middle dots. Compare the hovered custom row with selected `#2A231B` at 60% over base. Pills 11 with 1 by 7 padding: `default` amber on 14% accent, `changed` muted on selected. Check Full access in warning colour. |
| s2, actions | Check right alignment and order: outlined Start, Set default, Edit, Copy, then Reset or Remove when applicable. Ghost actions have no visible border. All 12 sans, padding 3 by 9. One left outlined Add profile after 12. No repeated Add under populated groups. |
| s2, footer | Height 24 with top rule, 12 side inset, gaps 18. Green `#7FCB8A` dot, `Host connected`, `Protocol version <negotiated>` at left in muted 11. No centre text, path or second gear. |
| s5, grid | Maximum 640, label column 150, gap 14, row gap 9. Check left labels in secondary 13, vertically centred beside controls. Name then Command use remaining width. Model, Reasoning effort and Permissions use short controls. Arguments with muted `None` when empty spans the control column. All six fully visible before scrolling in the reference state. |
| s5, controls | Sunken `#13100C`, subtle 1 outline. Inputs mono 13 with 5 by 9 padding. Selectors 13 sans, padding 4 by 10, 8 before muted caret. No floating labels. Compare active fields with actual PR #77 values and separately check disabled `From your Codex config` selectors and muted explanation when unsupported. Extra read-only hints use muted 12 mono. Errors sit under their field in the control column. Check the scrolled form, checkbox, Copy as new profile, Cancel and amber Save. |

### D2: Draw one Windows Settings caption and keep native window behavior

- **Choice:** On Itsaplan 588 the owner chose “Yes, own bar and buttons” after DWM failed to paint usable native buttons in the restored probe. In Settings only, Flutter draws menu, title, gear and minimize, maximize/restore and close. Linux and macOS keep the native caption with Settings tools in the client. No duplicate bar. Keep the existing top-level HWND and overlapped styles and restore ordinary chrome on exit or failure.
- The runner owns physical resize edges, maximized work-area insets, per-window DPI, the native system menu, and native system commands. Reclaim the native caption via WM_NCCALCSIZE and a frame change. Route unused band space to HTCAPTION for drag and double-click and support caption right-click through the system menu. Keep the Flutter controls keyboard-operable with semantic names and themed hover, pressed and focus states. Maximize changes to Restore when the OS reports a maximized window. Try OS Snap Layouts via HTMAXBUTTON over only the maximize/restore target, without double dispatch or losing keyboard activation. If that cannot coexist with reliable mouse, keyboard and accessibility activation on the actual runner, retain reliable controls and report the missing Snap popup as a visual/interaction difference on item 588.
- Native and drawn Close converge on the existing WM_CLOSE exit coordinator; gear and in-page Close remain guarded Settings exits. Window buttons and dragging remain active above Flutter modals like ordinary Windows chrome; the modal blocks Settings menu and gear, and duplicate quit stays guarded. Keep the caption in High Contrast and apply the Windows system palette to background, text, controls and interaction states; use Lattice again when the OS turns it off. Fall back to the ordinary caption and usable in-page Settings navigation on setup or live geometry failure.
- Use one window-lifetime appearance bridge. Send mode, logical hit zones and `minimize`, `toggleMaximize` and `close` commands to the runner; dispatch accepted commands to native system commands, with `SC_CLOSE` entering `WM_CLOSE`. Reject stale commands at dispatch. The snapshot reports revision, serial, insets, maximized/minimized state and contrast palette. Send mode changes from committed destination transitions, not build. Serialize with one pending latest revision and accept only current metrics with increasing serial. Bound notifications to one in flight and the latest pending snapshot. The child paints the entire band; only native drag and optional Snap hit zones are transparent to the child. In the Snap path the runner reports hover/press/leave and owns pointer release and its single native toggle; keyboard/accessibility use the command bridge. Do not have both the runner and Flutter handle the same pointer release. Restore title, frame, insets and subclasses on exit, disposal or failure; start each Flutter session with a normal-mode reset. Defer geometry metrics while minimized.
- **Rejected:** Sharing DWM button painting in the restored custom frame failed on the actual runner. A second title strip breaks the drawing. Moving quit policy into Settings would bypass the exit coordinator.
- **Reversal cost:** medium
- **Important:** yes, user-visible controls and native behavior.
- **Chosen by:** user

### D3: Keep navigation and the editor mounted

- **Choice:** Keep the workbench stack, result and focus owner. Replace its ordinary status row only while Settings is open. Give Settings the existing restart and cleanup actions. Keep the overlay's keyboard scope. Use its section selection and guarded close for menu, gear, Close, Back and shortcuts. The header comes from the active list or form, not a second draft. Agents and Cancel call the existing return path, including cancellation for a picker-bound add. Preserve discard, modal priority, launch workspace and focus return.
- Keep one keyed section and editor, stable controllers, focus and scroll state across resize, host changes and caption updates. Use the 150 column below 960 wide, otherwise 210. Below 720 use the existing section menu and Start/More policy. Hide the routine footer and bottom link in editors below 500 logical pixels of window height. Use a compact recovery row on loss or unresolved cleanup even there. Keep Close pinned and scroll the body. Under constrained width or enlarged text wrap summaries, then actions, and stack field labels only when a usable control will not fit. Preserve logical traversal order, selected semantics, focus rings, disabled reasons and full readable values.
- **Rejected:** A new route or separate short editor would split focus and draft lifetime. Reusing the ordinary footer unchanged would double the gear and shrink the form.
- **Reversal cost:** low
- **Important:** yes, changes visible navigation and responsive layout.
- **Chosen by:** agent

### D4: Project one runtime snapshot into the card and rows

- **Choice:** Render the stored global level with the existing picker mapping, not default-profile overrides. Keep immediate writes and refusal feedback. Use the same supported groups, statuses, managed flags and action guards. Prefer the host's applied level and substitution, or explicit not-applied result. For missing status use the existing capability-aware mapping. Never show applied Codex settings without negotiation. For applied rows show profile model and effort or `agent default` and `default`. Use `all agents (<level>)` for inheritance and the level alone for an explicit choice, naming any replacement and requested level. Colour each Full access level, not arbitrary user text. Show `Model, Effort, Permissions from your Codex config` for unnegotiated Codex.
- For every Claude Code row show the final path component of the Claude program, never the adapter's Node executable. Use `program` on a built-in or the profile's own `CLAUDE_CODE_EXECUTABLE` environment entry on a custom profile, otherwise `claude`. A copy carries that override in its environment (`lib/src/settings/agents_settings.dart:564-570`, `packages/host_protocol/lib/src/messages.dart:2009-2015`). Do not read the process environment. For other kinds show the runtime command name on a built-in and the final path component of `executable` on a custom row. Keep the full launch command available on focus/hover and in Edit, never in the saved short form. Keep unsupported groups' `Copy as new profile` and Remove only (`openspec/specs/workbench-layout/spec.md:831-838`), retained edits' Reset only and empty-group guidance. Keep Start visibly disabled with its reason where blocked. Preserve the picker and launcher outside Settings.
- **Rejected:** A second view model persisted with the profile would duplicate effective permissions and go stale on reconnect. Parsing arguments to guess the program risks showing a wrapper or argument as the command.
- **Reversal cost:** low
- **Important:** yes, changes visible values.
- **Chosen by:** agent

### D5: Reflow existing fields rather than rebuild their values

- **Choice:** Keep the draft and validation path. For a locked kind use the breadcrumb, not a disabled kind field. Add or Copy with changeable kind keeps the selector. Use `Agents › <profile>` for edits, the add/copy purpose for new drafts. Keep the actual editable Command, including Claude's optional program and detected adapter explanation. Never write a hint into a field. Show reported models with Other... and a free-text control when needed, or free text alone with no reports. Keep the existing effort and permissions options. Without negotiation show the disabled config state without clearing stored data.
- After Arguments show a distinct read-only detected prefix and explain that extras follow it, then conflict fixes, Environment with `NAME=value` per line, default choice and applicable actions. Keep multiline and preserved unrepresentable values intact. Retain the default lock, managed argument conversion rules, save identity and unknown outcome. Scroll the first invalid field into view on refusal. Reuse semantic roles and add missing Settings-specific values to the theme rather than modifying global component defaults. Check all new composited pairs at 4.5:1 for text and 3:1 for strong edges and focus.
- **Rejected:** Converting the screen into a second editable profile representation risks dropping arguments on save. Global compact Material defaults would resize unrelated views.
- **Reversal cost:** low
- **Important:** yes, changes what users see.
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Whole Settings page | Codex-only, second strip | medium | yes | user |
| S2 | Data | Current controls and commands | Revert Codex, shorten saved paths | low | yes | user |
| D1 | Fidelity | Binding s2/s5 with item 588 decisions | Similar components | medium | yes | user |
| D2 | Frame | Kumiko draws the Windows Settings caption and buttons | Shared DWM painting or duplicate controls | medium | yes | user |
| D3 | Navigation | One mounted overlay | Separate routes | low | yes | agent |
| D4 | Summaries | Current list snapshot and Claude program, including copies | Stored projection or adapter name | low | yes | agent |
| D5 | Form | Reflow existing controls | New draft or global defaults | low | yes | agent |

## Assumptions

- A1 probe result: on Windows 11 build 26300.9974 at 100%, restored DWM glyphs were absent despite valid hit targets; a 1 px inset did not recover them and retaining the resize inset produced clipped fragments. Native glyphs painted maximized. The owner replaced the shared-button assumption with D2 above.

## Carried constraints

- C1: Settings paints Windows controls; OS operations and quit retain their existing authorities. Kind: invariant. Destination: ADR 0025.
- C2: Shortening a displayed command never changes the launch. Kind: invariant. Destination: spec: specs/settings-window/spec.md → Requirement: Runtime profiles show command and settings beside their actions.
- C3: The same form survives responsive changes. Kind: invariant. Destination: spec: specs/settings-window/spec.md → Requirement: Settings follows the approved window and navigation drawing.

## Diagrams (FULL)

T1, components:

```mermaid
flowchart LR
  Page[Workbench page] --> Overlay[Settings]
  Overlay --> Agents[Agents list or draft]
  Agents --> Controller[Workbench controller]
  Page --> Frame[Window frame owner]
  Frame --> Runner[Windows runner]
  Runner --> DWM[Native frame]
  Overlay --> Theme[Lattice]
  Frame --> Theme
```

T2, Windows caption:

```mermaid
stateDiagram-v2
  Normal --> Switching: open
  Switching --> Shared: active and current
  Switching --> Normal: inactive and current
  Switching --> Switching: newer target
  Shared --> Switching: leave
  Shared --> NativeOnly: metrics lost
  Switching --> NativeOnly: failed entry
  NativeOnly --> Normal: leave
```

T3, close during entry:

```mermaid
sequenceDiagram
  participant P as Page
  participant F as Frame owner
  participant R as Runner
  P->>F: Open 1
  F->>R: Enable 1
  P->>F: Close 2
  R-->>F: Metrics or reply 1
  Note over F: Ignore old geometry
  F->>R: Restore 2
  R-->>F: Normal 2
```

T4, data across the platform boundary:

```mermaid
flowchart LR
  Mode[Mode, revision, tool geometry and window commands] --> Channel[Windows appearance channel]
  Channel --> HWND[Window and band hit zones]
  OS[DPI and maximized state] --> HWND
  HWND --> Snapshot[Revision, serial, insets, state, contrast and NC pointer feedback]
  Snapshot --> Band[Flutter layout and diagnostics]
  X[Native and drawn Close] --> Quit[Existing quit channel]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authority |
|---|---|---|---|---|
| Destination, return focus and result | Workbench page | One opening | Guarded leave, Start or picker completion | Page |
| Selected section and discard guard | Overlay and Agents respectively | Opening | Close | Their mounted state |
| Draft and save attempt | Profile editor | Edit | Save, discard or deliberate copy, never layout | Editor until acknowledged |
| Stored settings/defaults | Host | Profile lifetime | Refreshed snapshot after mutation or restart | Host, not painted strings |
| Desired frame and latest accepted metrics | Window bridge | Flutter window | Revision on transition, serial on resize | Latest page intent for mode |
| Applied mode, regions and serial | Runner UI thread | HWND | Recompute or release per D2 | OS geometry |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Runner | Unsupported bounds, region or frame call | Roll back to ordinary frame, remove custom hit zones, report operation and OS result | Next explicit open only | Developer log, visible normal caption, blocks fidelity sign-off |
| Bridge | Missing handler, failed reply or teardown | Invalidate band and stale callbacks, request normal mode if available, keep in-page navigation | Idempotent restore | Developer log and user |
| Agents | Load or level write fails | Show reason and last confirmed level only, no stale controls on loss | User can choose again | User |
| Editor | Save refused or connection changes | Retain values and field errors or unknown outcome, restart when offered | Same profile ID on explicit retry | User |
| Window | Native quit cancelled or process exits | Cancel preserves Settings, actual exit releases frame and unsaved form memory | Normal quit policy | User via existing exit dialog when applicable |

## Resource Bounds (FULL)

| Work | Bound | At limit | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Mode and metrics messages | One call and one latest desired mode. One outstanding metrics notification and one coalesced latest snapshot. Fixed scalar payloads. | Replace pending values, acknowledge even stale metrics | Local synchronous handler, no timer or blocking wait on Dart | Same space during resize storms, no per-event queue |
| Native frame | One child region, one subclass, one saved normal frame per window | Replace or release, no accumulation | Synchronous UI operations | Same handles after repeated toggles |
| Rows and editor | Current list only, one draft, limits at `openspec/architecture.md:251` and `packages/domain/lib/src/profile/profile.dart:10-30,309-310` | Scroll, wrap, preserve existing save rejection | No new I/O or deadlines | 40 rows scroll, 400 exceeds the user profile cap. No extra model cache or per-row calls. |
| Edits and navigation | One discard dialog and one current save attempt per editor | Disable duplicate submits, reject duplicate leave | Existing host completion or disconnect | No replay or new retries |

## Flow & State Gaps (FULL)

- Open from every entry, including failed-pane Edit and picker Add. Start restores the workbench and launches on the captured project. Keep editing and cancelled quit never request a different frame. A modal owns Settings input; window commands and caption drag remain live.
- Resize or restore during entry uses D2's revision and serial rules. Defer applying geometry until the native window is visible and not minimized. Do not treat minimization as lost button support. A discarded reply cannot reinstall hit targets. No target survives window destruction.
- Host restart is not a window restart. Leave the editor attached, ignore replaced attempts, refresh host capabilities and show the actual effective state. Never turn no evidence into an applied level. No native config writes or live chat changes.

## Mechanism Ledger (FULL)

| Mechanism | Build? | Reason | What would change the decision |
|---|---|---|---|
| Single frame owner, revision and coalescing | Yes | Closing during entry or a DPI burst can leave dead input zones | A synchronous shared layout owner |
| Native rollback and early runner proof | Yes | Broken non-client routing could leave an unusable window | A platform-provided shared toolbar with native controls |
| Existing leave and draft guards | Reuse | Resizing and new exits must not discard edits | A different editor lifecycle |
| Second runtime cache or new host endpoint | No | Current snapshot supplies row data | A missing authoritative field |
| Pixel-golden CI against browser files | No | Different rasterizers, and the drawing is a human reference | Approved deterministic shipped rendering fixture |

## Risks / Trade-offs

- Native hit testing cannot be proved by a widget test. Exercise the real child and parent before finishing the page. A fallback capture does not pass.
- Matching density can hide long values or truncate a translation. Check focus navigation, long names, narrow width, error rows and enlarged text separately from the two fixed-size pairs.
- Before asking for the owner walk or opening a PR, capture both states with comparable data and no debug ribbon. Place each approved window left of its unscaled build. Post both pairs and a per-element difference list on item 588. Fix every unapproved difference or get an individual decision. A changed design needs an owner-approved replacement reference. The code reviewer must compare both pairs with the list. An omitted difference or missing pair blocks shipping.

## ADRs

- In force: ADR 0014 decision 1 owns quit. ADR 0020 decisions 1-5 govern tokens, contrast and native buttons. ADR 0023 decisions 1-3 and 6 govern profile edits and capability-sensitive display, with negotiated Codex governed by the current Codex spec.
- ADR 0025 supersedes ADR 0020 decision 5 only for the Windows Settings caption. ADR 0014 decision 1 still owns quit; accepted ADRs are unchanged.
