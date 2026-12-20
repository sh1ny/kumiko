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
