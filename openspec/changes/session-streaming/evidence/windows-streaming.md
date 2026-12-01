# Windows streaming evidence

Build `09ce6beb389efde7ac8711d0a4671197af708073` ran on Windows `10.0.26300.0` with Flutter `3.50.1` and Dart `3.14.0`. The debug workbench connected to the release host. Hot reload passed and Dart reported no runtime errors.

## Codex stall and retest

In the first walk (Itsaplan item 223, `e6533`), the owner saw Claude and OMP stream. The Codex 0.172.0 pane showed the preamble and stayed Running. The exact Codex turn was `01a23287-47a4-7401-abc4-82ff4148bdd9` in the blackgrid workspace. The native app-server trace (`logs_2.sqlite`, rows `10703100` through `10703113`) records 14 outgoing text deltas for the preamble shown in the pane. The last outbound notification was `hook/started`, row `10703123`. The trace records no later text or reasoning deltas and no command or file-change item start for that turn.

The native rollout shows a Code Mode command trying to read the `unslop` skill, several waits on that command, and another attempt after the owner sent a follow-up. Codex did not write the requested prose to a scratch file or produce a final prose item. The rollout has a second commentary line, but the app-server trace does not show it reaching the outbound queue. The original host did not retain the stdio bytes. The evidence places the stall in the native tool-read path, not in Kumiko dropping text that Codex sent.

The owner approved a text-only retest (`e6768`) and observed all 50 numbered lines stream while the tab said Running (`e6785`). The retest used the same Kumiko build and Codex version, a clean folder and a separate Kumiko profile. A temporary forwarding executable captured selected events from the installed Codex app server's stdout and forwarded the bytes unchanged. Turn `01a233b6-a0f5-7ec2-b257-9c538c6efb92` emitted 625 `item/agentMessage/delta` notifications. The concatenated 2,864 characters match the persisted final answer exactly and contain items 1 through 50 in order. The capture records no tool items and ends with `turn/completed` status `completed`.

## Owner walk

The owner reported that Claude Code, Codex and OMP streamed at the same time (Itsaplan item 223, `e6807`). The owner switched away from one chat and returned to the current transcript without restarting it. The transcripts were at the bottom each time the owner switched back (`e6821`). The owner did not scroll away during a stream or use **Jump to latest** during this walk.

The screenshots posted to item 223 (`e6809`) show [Codex App Server 0.172.0](codex-streaming.png) and [OMP RPC 19.4.0](omp-streaming.png) streaming, and [Claude Code 2.1.334 via `@agentclientprotocol/claude-agent-acp` 0.99.1](claude-streaming.png) after its reply completed. The installed CLIs reported the same Codex and OMP versions and Claude Code `2.1.334`. These three screenshots do not show the Jump control.

## Jump to latest capture

A temporary Flutter input harness drove the unchanged Kumiko app and release host against the installed Codex App Server `0.172.0`. It sent a wheel event while a live reply was Running. [The paused transcript](jump-to-latest-paused.png) shows an older reading position and **Jump to latest** with `2 new`. After the harness tapped the control, [the newest output](jump-to-latest-following.png) appeared and the control disappeared. The transcript had keyboard focus, and it stayed at the bottom as more lines arrived. The harness took both images from the real Flutter workbench; it did not supply transcript data.

The automated checks are `Jump follows new output, restores focus and clears the line count` and `Manual return to bottom resumes following` in `packages/desktop/test/agent_streaming_test.dart`. The owner posted the three runtime screenshots to item 223. The worker did not have an Itsaplan write route for the supplementary Jump images, so the PR links those images alongside the owner screenshots.

## Automated checks

The five affected desktop test files passed 160 tests, including per-pane build counts, ordered batches, block render reuse and Jump to latest. `openspec validate session-streaming --strict` and the `mise run check` commit gate passed. `mise run test:host` passed 1,291 tests with 31 platform skips. `mise run audit` passed the dependency audit and reported the existing qualification record as `ACCEPTED`.
