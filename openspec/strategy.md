# Kumiko Strategy

Source record: [`openspec/changes/document-kumiko-direction/`](changes/document-kumiko-direction/proposal.md) (reviewed product direction). This page summarises it; the capability specs and design decisions D1-D66 there remain the detailed reference.

## Purpose

Kumiko is a Flutter desktop environment for agentic software development on Windows, Linux and macOS. It puts existing coding-agent runtimes (Claude Code, Codex, OMP), real terminals, source control and lightweight editing in one workbench. It adds optional shared project planning for teams without turning the user's machine or private work into a server replica.

## Users

- **Solo developer working with coding agents.** Opens Kumiko, works in a local checkout with a real agent and a real terminal immediately, with no account, server or plan. Scratch opens empty with **New terminal**, so the user can start a terminal there, outside any project, before opening any folder. Needs a reliable daily-driver workbench and close/reopen behaviour that tells the truth.
- **Small team or company self-hosting coordination.** Shares plans, tasks, milestones, documents and human chat through an optional self-hosted team server with company sign-in. Needs private development (transcripts, terminals, working copies) to stay on each member's PC.

## Boundaries

- Solo use never requires a Kumiko account, team server, Docker or network backend (D1, D41).
- Shared records require the team server. There is no offline synchronization or hidden mutation queue (D2).
- Private development data never travels through the team server, including to administrators (D29).
- Kumiko does not build an agent runtime, manage AI-provider accounts or billing, or replace native runtime configuration (D6, D14, D20).
- No client telemetry or crash-report collection. Telemetry-free builds omit the capability entirely (D25).
- No process survival after a tab or the app closes in initial scope. Reopen restores layout and supported saved conversations only (D7).
- Freeform human/agent work, not an execution pipeline or autonomous orchestrator (D3).
- Not a full IDE: no debugger, broad LSP framework or extension marketplace.

## Success measures

1. A new user goes from first launch to a working agent session and a real shell in a local checkout on each supported OS, without creating an account, plan or server.
2. Close, exit and reopen never report a process as running when it is not, and never lose saved conversations, unsent drafts or unsaved file edits without an explicit user decision.
3. No private development data is reachable through any team-server API, export or administrator surface. This is verified by tests at the boundary, not asserted.
4. The author uses Kumiko as their primary agent workbench for ordinary development.

## Tracks

- **Local development loop:** workbench, terminals, agent sessions, recovery.
- **Agent integration:** runtime adapters, Kumiko tools, personal agents, usage statistics.
- **Projects and source control:** one surface per checkout, files, editor, Git panel, review, Tasks from GitHub.
- **Frame and look:** the Projects / Agents / Planning modes, and themes built on semantic tokens with Lattice as the default.
- **Planning and documents:** plans, tasks, milestones, documents, locally first, then shared.
- **Team and operations:** team server, identity, access, integrations, updates, backups, diagnostics.

## Assumptions

- The first milestone targets the local loop. Planning and team collaboration follow in later milestones without reducing the agreed product scope.
- Claude Code via ACP is the first structured runtime (user decision, 2026-10-28). Codex follows through its native App Server (ADR 0015, owner decision 2026-11-10, replacing the earlier ACP plan) and OMP through native RPC (ADR 0016).
- Windows is the current delivery and qualification target (user decision, 2026-11-08, superseding the all-platform milestone gate of 2026-10-28). Linux/macOS ports and qualification follow in a later milestone; the long-term product scope remains cross-platform.
- Dart is the implementation language for the desktop, the execution host and any future team server. Native code is used only where a platform API demands it (PTY, terminal emulation core).
- Licensing of reference applications and selected packages is reviewed before the first distributed release; it does not block development.
- A *project* is one repo with its checkouts (its main folder and git worktrees), or one folder without a repository and its single checkout, and the planning container is a *plan*: one per project by default, able to list several projects (owner decisions, 2026-11-27; direction D56). Older text that says "workspace" means a checkout, and "project" in a planning sense means a plan.
