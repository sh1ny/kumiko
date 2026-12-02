# Lattice on Windows

The captures are from the native Kumiko workbench on Windows 11 build `10.0.26300`, 2026-12-02 at 10:25 UTC. Windows default app mode was Dark (`AppsUseLightTheme=0`). The debug build was `a6cbdca7de`; it used a scripted ACP chat and a real PowerShell terminal. The Windows caption log reported no errors. Both PNGs are 1280 × 720.

| Capture | Local file | What is visible |
|---|---|---|
| Workbench | `F:\Dev\Orca\Workspace\kumiko\theme-tokens\.dart_tool\theme-tokens-evidence\lattice-workbench.png` | Native caption and window buttons, the existing split, a focused chat composer, Markdown heading and code, a pending approval card, and terminal normal/bright ANSI and RGB text. |
| Shell profile dialog | `F:\Dev\Orca\Workspace\kumiko\theme-tokens\.dart_tool\theme-tokens-evidence\lattice-shell-profile.png` | Native caption and Lattice profile fields; the window was inactive and the capture does not show keyboard focus. |

On 2026-12-02 both PNGs were attached to Itsaplan issue `KUMIKO-84` and item 255.

## Owner walk

The owner recorded **PASS** on item 255 for `lattice-walk-ff173c9` with Windows default app mode set to Light. This walk is separate from the dark-mode captures and the automated Windows checks.

## Checks

- `a6cbdca7de`: 248 targeted desktop widget and streaming tests, 105 targeted terminal tests, and 171 source-guard and workbench tests passed. Windows native tests passed: 12 terminal, one caption readback, and two native Close tests. The native font probe also passed.
- `ff173c9e5f`: 39 targeted focus, contrast, workbench, widget and exit tests passed. These cover the later primary-button hover and press fills and the two-edge keyboard focus ring. `mise run check`, `mise run audit` and `openspec validate theme-tokens --strict` passed. The native walkthrough fixture built and opened at this revision. Claude pre-ship and GitHub Codex code and security reviews reported no findings.
- `d8238844d3`: The native Windows colour-bar test passed all 256 indexed colours and the truecolour samples against the release host. This fixes the obsolete ANSI 0–15 expectations caught by Ubuntu CI; it does not change the app binary's theme. Targeted analysis, `mise run check`, `mise run audit` and strict OpenSpec change validation passed. The [native CI matrix](https://github.com/sh1ny/kumiko/actions/runs/46867454205) passed on Windows, Ubuntu and macOS.
  The earlier [Windows host failure](https://github.com/sh1ny/kumiko/actions/runs/46863878407/job/143400247316) was in an unchanged Codex Stop test: it observed the result before the separately published idle state. No host code or test was changed and the red run was not retried.
