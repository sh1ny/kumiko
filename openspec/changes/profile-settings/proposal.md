# Proposal

## Why

The owner wants a Settings window for Kumiko like Orca's: a window with sections, not a dialog off the + menu (2026-12-19). Its first section is Agents. It holds the runtime profiles, with built-in profiles the user can edit, one Permissions level for every agent, and per-agent options (model, reasoning effort, the level). The grouped profile list from `per-agent-default-profiles` moves into it.

This change was split from `per-agent-default-profiles` after that change's third design review. It must close the review's critical and major findings (C1–C4, M1–M9 in `6e3c190:openspec/changes/per-agent-default-profiles/review.md`). The central one: the window must never show a Permissions level that does not take effect. A stored argument such as `--approval-mode yolo` must not override it, and a Claude Code adapter that cannot confirm its settings must not start as if it had.

Milestone: M2, where the owner placed this change after `per-agent-default-profiles` and before `codex-session-speed`, which builds on the fields added here. It advances no user-verified exit criterion. The window changes what Kumiko shows, so the Itsaplan item gets screenshots before the change is called ready (project rule).

The approved drawing is `design/profile-settings/index.html`, with screenshots in `design/profile-settings/screens/`. Owner answers of 2026-12-19 are recorded in its last section.

## Branch gate

The Specwright branch gate was checked by hand, following the owner's rule for Kumiko. This worktree was already on `feat/profile-settings`. The branch was clean and at main `8eb26cf3fb`, and no archived change has this name. The gate stopped only because the checkout was not on main.

## What Changes

- **Settings window.** A full-window view over the workbench. It opens from a gear in the status bar, from Ctrl+, (Cmd+, on macOS) and from the + menu's **Agent settings...**, which replaces **Runtime profiles...**. A failed pane's **Edit profile** and the picker's **Add profile** open it at that profile's form. It has a section list, and only Agents is built. Leaving with unsaved edits asks first. The workbench stays mounted underneath, so terminals and chats keep running.
- **Permissions for all agents.** One level for every agent: Ask, Accept edits, Approve for me or Full access. It starts at Full access. A profile can set its own level or follow this one. Where an agent cannot do a level, it uses the nearest stricter one it can do, and the window and the chat say so.
- **Per-profile Model and Reasoning effort.** Each profile gains Model, Reasoning effort and Permissions. Unset means the agent's own setting for model and effort, and the all-agents level for Permissions.
- **Editable built-in profiles.** The user can edit the detected Claude Code, Codex and OMP profiles. Kumiko stores only the fields that were changed, keeps the detected launch base and offers **Reset**. User profiles keep their stored argv.
- **Settings Kumiko manages are never set in Arguments.** For each kind, the arguments that would set model, effort or permissions are refused when saving, flagged in the list, and refused at start and Continue before any process starts. Nothing is rewritten silently.
- **Claude Code applies and confirms settings.** Once the desktop has attached to a new or continued session, Kumiko sets mode, model and effort through ACP `session/set_config_option`. The chat becomes ready only when the adapter's last answer shows every value asked for. An adapter version not qualified for settings refuses the start by default and offers **Start anyway**. That runs one session on the adapter's own settings, and its chat says plainly that Kumiko's level, model and effort are not applied.
- **OMP applies settings through its command line.** Kumiko puts `--approval-mode`, `--model` and `--thinking` before the profile's own arguments. Separately owner-approved live RPC probes of the three native approval modes establish the settings minimum. Full OMP qualification still requires its own owner-approved Windows desktop walk.
- **Codex shows its fields but does not apply them yet.** Until `codex-session-speed` is built, the Codex form fields are disabled, with the reason that Codex uses its own config.
- **The chat shows what it started with.** For example *Started with Accept edits · model opus · effort high, confirmed by Claude Code*, or that Kumiko's settings were not applied. A running chat keeps its settings when a profile is edited.
- **BREAKING (protocol):** the desktop-host protocol moves up by one (4 → 5). The runtime profile messages gain the new fields, the effective settings, a fingerprint of the effective launch configuration and a list generation. Every change answers with the list built in its own transaction. A new message gets and sets the all-agents level, and an agent event reports the applied settings.
- **Store:** schema 10 → 11. Profiles gain three nullable columns, built-in overrides get a table, and the all-agents level is a setting row. Existing profiles keep their meaning, with the new fields unset.
- **Roadmap:** the Later entry *Settings panel* becomes *Settings window*, with a note to move it into its own OS window once Flutter multi-window is stable.

## Capabilities

### New Capabilities

- `settings-window`: the Settings window: how it opens and closes, its sections, unsaved-edit protection, and the Agents section with its level picker and profile form.

### Modified Capabilities

- `agent-runtimes`: built-in profiles become editable through stored overrides. Profiles gain Model, Reasoning effort and Permissions. The all-agents level and the nearest-stricter rule are added. Managed arguments are refused. Claude Code applies and confirms its settings, with the Start anyway path. OMP appends its settings arguments. The OMP argv scenario changes because Kumiko now appends arguments.
- `agent-sessions`: the chat reports the settings it started with, or that Kumiko's were not applied, accepts a prompt only after showing them, and running chats keep their settings.
- `omp-sessions`: OMP starts each session with the approval mode for its Permissions level instead of leaving the native policy alone. One-shot approvals, declined dialogs, no synthetic prompts and the not-a-sandbox notice are unchanged.
- `desktop-host-protocol`: protocol 5. Mutations answer with the list and a generation, and the list reports effective settings and a fingerprint.
- `workbench-layout`: the + menu entry becomes **Agent settings...**, the grouped list moves into Settings, and a failed start offers **Edit profile** for every profile and **Start anyway** for an unqualified Claude Code adapter.

## Impact

- **Domain:** `RuntimeProfileDefinition` gains the three fields and their validation, plus the managed-argument rule per kind.
- **Host:** runtime profile service (override storage, one composition rule, effective settings, fingerprint, list generation, atomic save), store migration 11, agent service (argument check at start and Continue, Claude settings application, OMP settings arguments), qualification evidence (`settings` extra for the Claude adapter, OMP level runs).
- **Protocol:** `host_protocol` messages and version range.
- **Desktop:** new Settings view and Agents section, replacing `runtime_profiles_dialog.dart`; + menu, failed pane, picker and chat lines.
- **Docs:** `docs/qualification/` evidence for Claude settings and OMP levels, roadmap entries, an ADR for editable built-ins and managed arguments.
- **Depends on:** `per-agent-default-profiles` (archived). **Depended on by:** `codex-session-speed`, which applies the Codex fields and supplies the Codex managed-argument list.

## Decision Making

DECISION_MAKING: autonomous

- **Source:** setting

### S1: Settings fills Kumiko's window

- **Choice:** Settings is a full-window view inside Kumiko's window, over the workbench, with its own section list and close.
- **Rejected:** A separate OS window. Flutter's multi-window API is experimental in the pinned Flutter 3.50.3 (main channel and a feature flag). A dialog would not fit later sections. Moving to an OS window later is a roadmap note.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (owner answer 2, 2026-12-19)

### S2: Only the Agents section is built

- **Choice:** The window and its section list are built for more sections, and only Agents is built now. Later sections (General, Appearance, Terminal, Projects and Git, Shortcuts, Host and storage) and Settings search go on the roadmap.
- **Rejected:** Placeholder sections that show nothing, because empty entries look broken. Moving shell profiles in now, because that doubles this change.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (task brief: other sections as a roadmap note)

### S3: One Permissions level for every agent, starting at Full access

- **Choice:** An all-agents level that is always set and starts at Full access. A profile may override it. An unset profile level follows it.
- **Rejected:** A level per agent only, because the owner asked for one level for every agent. Starting at Accept edits, which makes OMP and later Codex ask before commands.
- **Reversal cost:** medium (the starting value changes what Claude Code does after the upgrade)
- **Important:** yes, changes behaviour users see
- **Chosen by:** user (owner answer 3, 2026-12-19)

### S4: An unqualified Claude Code adapter refuses, with Start anyway

- **Choice:** A Claude Code adapter version without settings evidence refuses the start by default. **Start anyway** starts that one session on the adapter's own settings, and the chat says Kumiko's level, model and effort are not applied.
- **Rejected:** Refusing with no way through, because a newer adapter would block all Claude work until Kumiko qualifies it. Starting silently on the adapter's settings, because the window would then show a level that does not apply.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** user (owner answer 4, 2026-12-19)

### S5: Built-in profiles become editable

- **Choice:** The detected profiles can be edited. Only the changed fields are stored, and **Reset** removes them.
- **Rejected:** Keeping built-ins read-only with **Copy**, because the owner asked for editable built-ins, and a copy stops following detection.
- **Reversal cost:** medium (stored overrides)
- **Important:** yes, binds future changes (stored data format)
- **Chosen by:** user (task brief)

### S6: Codex applies nothing in this change

- **Choice:** This change adds the generic fields and shows them for Codex as disabled, with the reason. `codex-session-speed` applies them and owns the Codex managed-argument list.
- **Rejected:** Applying Codex settings here, because the owner split that work into `codex-session-speed`.
- **Reversal cost:** low
- **Important:** yes, binds future changes (boundary with `codex-session-speed`)
- **Chosen by:** user (split relayed in msg_d3eadeb3e0c1)

### S7: Settings Kumiko manages are banned from Arguments

- **Choice:** An argument that sets model, effort or permissions for that kind is refused on save, flagged in the list, and refused at start and Continue. The form offers a fix the user picks.
- **Rejected:** Letting the stored argument win and showing it, because the window would show a level that is not applied (round-3 C2). Rewriting stored profiles on upgrade, because it changes saved data without the user.
- **Reversal cost:** medium
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent

### S8: Kumiko writes no native runtime config file

- **Choice:** Settings reach the agent only through the session (ACP calls, command-line arguments). `~/.claude`, `~/.codex` and OMP config files are never written.
- **Rejected:** Writing native config, because D14 respects native settings, and a shared file would change sessions Kumiko did not start.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S9: A running chat keeps the settings it started with

- **Choice:** Edits apply to the next start or Continue. Running chats are not changed.
- **Rejected:** Pushing new settings into running chats, because a level change mid-turn is unclear to the user and not qualified for any agent.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see
- **Chosen by:** agent
