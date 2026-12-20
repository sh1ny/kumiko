# Codex 0.179.0 on Windows, 2026-12-20

The gaming check exited 0. The installed Codex app-server ran against fresh scratch folders under `%TEMP%`, using the owner's normal sign-in and existing hooks. No Codex configuration or hook files were edited.

| Probe | Result |
|---|---|
| `thread/start`, workspace-write, `on-request`, reviewer `user`, no network override | `workspaceWrite`, empty writable roots, temp not excluded, exact requested cwd; network access reported `true`. |
| Same Start and `thread/resume` with `config: {"sandbox_workspace_write.network_access": false}` | Both reported `workspaceWrite`, empty writable roots, `networkAccess: false`, `excludeTmpdirEnvVar: false`, exact requested cwd, `on-request`, reviewer `user`. A tiny turn completed before the resume. |
| `thread/start`, `danger-full-access`, `never`, reviewer `user` | `dangerFullAccess`, exact requested cwd, `never`, reviewer `user`. A tiny turn completed. No sandbox setup timing or tool command was measured. |
| Root hook notifications on the first turn | `sessionStart`, `userPromptSubmit` and `stop` start/completion notifications carried the root thread ID and first turn ID on both runs. |
| `command/exec`, workspaceWrite, absolute system `cmd.exe`, 120000 ms, 4096 bytes | Refused before execution: `-32600`, `custom outputBytesCap is not supported with windows sandbox`. No bounded Windows preparation form was verified. No executable-resolution or preparation latency conclusion follows. |

The owner approved an explicit workspace network override with fail-closed verification, omission of Windows preparation, and `sessionStart` grouping by event kind after root verification (item 583). The probe did not qualify POSIX preparation or measure a Windows speedup.

## D3 — Windows private TEMP

This compatibility probe omitted `outputBytesCap`; it did not test or qualify a bounded Windows preparation command.

A native App Server `command/exec` with workspace-write wrote inside private `TEMP`. The root and profile namespace ACLs were unchanged. A live sandbox command was in the assigned Windows job; it exited on termination of that job. Ordinary recursive cleanup then failed with `WinError 5` on a directory created with a protected DACL granting only the sandbox SID. The owner accepted logging and retrying such directories on each startup, without privilege or workspace restriction, and accepted the root reparse check/use window (2026-12-20, item 583). The probe ran outside Kumiko's production launch path; it did not measure latency. The inaccessible fixture remains at `%LOCALAPPDATA%\Kumiko-private-temp-probe-private-temp-work-t44p25xr`.
