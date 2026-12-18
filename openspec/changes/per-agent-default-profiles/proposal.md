# Proposal

## Why

Kumiko keeps one default runtime profile for all agents. Setting a Claude Code default leaves Codex and OMP with none, so every Codex or OMP chat asks for a profile, and choosing a default in Runtime profiles does not start anything (owner, 2026-12-18, Itsaplan item 540). Each agent needs its own default, and a new chat for an agent should start with that default in one click.

This serves M2 (Daily-driver workbench, Windows), whose exit criterion is that the author completes ordinary development work in Kumiko, and it is an owner-requested insertion into M2's change list. That criterion is judged at the milestone close. This change also follows the UI evidence rule: screenshots of the new launcher and Runtime profiles go to item 540 before it is called ready (a task in tasks.md).

The approved start-flow mockup is `design/per-agent-default-profiles/index.html` (owner approval 2026-12-18, relayed by the coordinator). After trying profiles in the `project-frame` build, the owner asked that every profile be editable directly, that a row show the agent's command rather than `node.exe`, and that Model, Reasoning effort and Permissions be set in one form for every agent, because `codex app-server` refuses the bypass flag as an argument. The approved drawing is `design/per-agent-default-profiles/profile-settings.html` (2026-12-18), which replaces state 4 of the first mockup; Claude Code's command shows `claude`. The Specwright branch gate was checked by hand: this worktree was already on `feat/per-agent-default-profiles`, clean and at `origin/main` `bbf5322`, with `main` checked out in another worktree. The coordinator approved resuming on that branch.

## What Changes

- Each runtime kind (`claude-code`, `codex`, `omp`, and any later kind such as agy or pi) has at most one default runtime profile, stored apart from every other kind's. Setting one never changes another kind's default.
- A store migration keeps every stored profile and turns today's single default into the default of its own runtime kind. The old `default_runtime` setting stays in the store, unchanged and unread.
- When a kind has profiles but no stored default, its built-in profile, or else its first user profile, becomes its default. The first profile saved for a kind with no stored default becomes that kind's default.
- **BREAKING (protocol):** `runtime/list` reports a default per runtime kind instead of one `defaultId`. The protocol version goes up by one; desktop and host ship together.
- Starting a chat for an agent, from the + menu or from an empty project, uses that agent's default with no prompt. Each launcher entry names the profile it will start.
- The three "... with runtime profile..." launcher entries become one "Start with another profile...". It lists profiles grouped by agent and starts the chosen one once; it changes the default only when the user ticks "Make it the default".
- Runtime profiles groups profiles by agent, shows each agent's default, offers Set default per row, and adds a Start button on each row. An agent with no profile shows how to add one.
- A default that names a missing profile is reported for its agent and never replaced silently: starting that agent asks for one of its profiles. A default whose executable fails to start shows the reason in the pane and offers another profile of the same agent in the same pane.
- Fresh recovery (New session) and Continue fall back to the default of the session's own runtime kind, never another kind's.
- Every profile, built-in ones included, is editable in one form with Command, Model, Reasoning effort, Permissions, Arguments and Environment. A built-in keeps only the changes under its id; Reset removes them. Unset settings mean the agent's own default; stored profiles read as unset.
- One Permissions level for all agents, unset by default. A profile follows it unless it sets its own. The host applies the resolved settings through each runtime's own mechanism: Claude Code's ACP session mode and model, OMP's flags. How Codex applies them is `codex-session-speed`'s.
- `runtime/list` reports, per agent, which Permissions and effort levels it can honour, with reasons, and the models it last reported. A start with a setting its runtime cannot honour fails with the reason.
- Profile rows show the command as the user would type it (`claude`, `codex`, `omp`) and a summary of the settings; paths, Node and the adapter script move into the form's Advanced section.
- The roadmap gains a Settings panel entry under Later. This change builds no Settings panel, but the Runtime profiles body is one section that can move into it.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `agent-runtimes`: "One runtime profile is the default" becomes one default per runtime kind, with the migration, the automatic choice and the missing-default rules. Adds the profile settings, editable built-ins, the all-agents Permissions level and the per-runtime options. The per-kind report of `runtime/list` is specified here; the protocol version bump is a design matter and changes no `desktop-host-protocol` requirement.
- `workbench-layout`: "The launcher opens Claude Code sessions" becomes one launcher entry per agent that starts its default, plus "Start with another profile..."; adds the per-agent buttons in an empty project, the profiles section, the profile rows and the one profile form.
- `codex-sessions`: the scenario about another runtime's default moves to the per-kind wording.

## Impact

- Host: `RuntimeProfileService` (`packages/host/lib/src/agent/runtime_profile_service.dart`), the default lookups in `AgentService` start and Continue, and a new store migration step in `packages/host/lib/src/store/store.dart`.
- Protocol: `RuntimeListResult` and the protocol version in `packages/host_protocol/lib/src/messages.dart`.
- Desktop: `WorkbenchController.launchAgent`, `AgentController.newSession`, the + menu and empty state in `workbench_page.dart`, and `runtime_profiles_dialog.dart` (picker, no-profile prompt and the profiles section).
- Other changes in flight: `project-frame` (PR open) rewrites the same + menu and empty state, takes store version 9 and moves the protocol to version 3. This change is built after `project-frame` merges, rebased on it, and takes the next store and protocol versions. `agent-transcript-structure` (planning) is not expected to overlap; if it changes the protocol version or the store first, this change rebases after it and takes the next numbers.
- Domain: `RuntimeProfileDefinition` gains Model, Reasoning effort, Permissions and a revision (`packages/domain/lib/src/profile/profile.dart`).
- Runtimes: the ACP client and Claude Code driver (session mode and model), the OMP launch flags, and the Codex driver hand-off.
- `codex-session-speed` (planning) consumes the new profile fields and owns how Codex applies them; it builds after this change. Until then Codex reports these settings unavailable.
- Roadmap: `openspec/roadmap.md` gains the change in M2 and a Settings panel entry under Later.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: A default per runtime kind, not a default agent

- **Choice:** Each runtime kind keeps its own default profile. Kumiko does not add a "default agent"; the empty state shows one button per agent instead.
- **Rejected:** A global default agent plus per-agent profiles (Orca has one), because the owner asked for a default profile per harness, and a default agent would bring back a single global choice.
- **Reversal cost:** medium
- **Important:** yes, it changes what users see
- **Chosen by:** user (owner, item 540: "Each default profile is per harness")

### S2: No Settings panel in this change

- **Choice:** The Settings panel is a separate roadmap entry under Later. The Runtime profiles dialog keeps its place, with its body built as one section that the panel can host.
- **Rejected:** Building the Settings panel now, because it is a frame for every setting and would widen this change well past one PR.
- **Reversal cost:** low
- **Important:** yes, it changes what users see
- **Chosen by:** user (task brief: "The full Settings panel is NOT built here")

### S3: One "Start with another profile..." entry replaces three

- **Choice:** One launcher entry opens a picker grouped by agent; picking starts once, and the default changes only when "Make it the default" is ticked.
- **Rejected:** Keeping "Claude Code / Codex / OMP with runtime profile..." per agent, because three entries for the exception crowd the menu and grow with every runtime added.
- **Reversal cost:** low
- **Important:** yes, it changes what users see
- **Chosen by:** user (approved mockup, state 1 and 3)

### S4: Build after `project-frame`

- **Choice:** Plan now. Build after `project-frame` merges, rebased on it, taking the next store and protocol versions.
- **Rejected:** Building on today's main in parallel, because both changes rewrite the + menu and empty state and claim the same store and protocol version numbers.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S5: One profile form with the same settings for every agent

- **Choice:** Every profile, built-in included, is edited in one form: Command, Model, Reasoning effort, Permissions (same as all agents, ask, accept edits, approve for me, full access), Arguments and Environment. Kumiko maps them to each runtime's own mechanism; a level a runtime cannot honour is shown unavailable with the reason. Claude Code's command shows `claude`.
- **Rejected:** Raw arguments for permissions, because `codex app-server` refuses the bypass flag; read-only built-ins with Copy only.
- **Reversal cost:** medium
- **Important:** yes, it changes what users see
- **Chosen by:** user (owner feedback on item 540, approved drawing `profile-settings.html`)
