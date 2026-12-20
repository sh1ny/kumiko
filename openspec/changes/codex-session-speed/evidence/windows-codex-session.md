# Windows Codex session evidence — 2026-12-20

Kumiko desktop and release execution host built from `9d1d931fe0`; Codex App Server 0.179.0. An isolated Kumiko profile selected a fresh detached Git worktree. The user's existing Codex authentication and hooks were used unchanged.

## Window captures

| Capture | Observed in the running Windows window |
|---|---|
| `waiting-for-verified-settings.png` | Accept edits chat starting; settings have not arrived and Send is disabled. |
| `full-access.png` | Verified Full access, reported `gpt-6.1-sol`, requested `medium`; session and turn hooks show real durations; no preparation line. |
| `accept-edits.png` | Verified workspace-write with network off, reported `gpt-6.1-sol`, requested `medium`; a sandbox command wrote inside the unit's private `TEMP`, then the model answered. |
| `hook-overflow.png` | Eight separate read-only PowerShell calls in one real Accept edits turn produced 20 turn hooks: 16 displayed and `4 more omitted`. |

Images are staged at `F:/temp/kumiko-codex-session-speed/screenshots/` for the coordinator to attach to Itsaplan item 539. Posting has not yet been confirmed.

## Two real Accept edits runs

The release host opened two successive chats in a second fresh detached worktree. Both used Accept edits (workspace-write, network off), `gpt-6.1-sol`, and requested `medium`. Each prompt asked for one non-elevated PowerShell call to write a marker in `TEMP`, print the path, and reply `OK`. The first trial used the fresh worktree; the second reused that worktree but got a fresh unit directory.

| Observation | First session | Second session |
|---|---:|---:|
| Start RPC to receipt of verified settings | 1.935 s | 0.844 s |
| Send RPC to first assistant text, including commentary | 11.763 s | 14.311 s |
| Send RPC to first command event | 16.259 s | 17.489 s |
| First command event to matching terminal command event | 1.589 s | 0.306 s |
| Send RPC to `agent/turnEnded` | 24.944 s | 23.073 s |

These are desktop-client protocol receipt times measured with a monotonic clock, not OS process launch or CPU times. They are not timing gates. This command-writing probe is not the original tiny-prompt acceptance run and must not be directly compared with the report's 29.1 s and 4.7 s first-answer rows.

Both sandbox commands wrote their marker inside the unit folder. The root and profile namespace still had protected owner-only ACLs after each command, with matching descriptors across trials. Both folders and ordinary sandbox-created files disappeared after settlement. No Windows preparation event was emitted. The Windows integration suite separately exercises inaccessible leftovers: each failed sweep logs the unit, continues reclaiming other folders, and retries on a later start without restricting the workspace. The real restricted-directory fixture from the earlier compatibility probe is still at `%LOCALAPPDATA%\Kumiko-private-temp-probe-private-temp-work-t44p25xr`; the owner will remove it.

The owner's separate acceptance run, the follow-up decision, and CI bundle walk remain open.
