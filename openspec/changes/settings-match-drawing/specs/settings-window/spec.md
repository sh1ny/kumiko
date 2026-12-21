# Spec Delta

## MODIFIED Requirements

### Requirement: Settings covers the workbench without stopping it

Settings SHALL cover the workbench in the same window. Terminals, chats and saves SHALL go on as before. Closing Settings SHALL show the same tab, panes and focus as before it opened. Settings SHALL replace the ordinary status bar with a compact host and protocol footer, hidden in the short editor. Host loss, restart when offered and unresolved cleanup SHALL remain visible or directly accessible even without the footer.

#### Scenario: Terminal output while Settings is open

- **WHEN** a terminal is printing output and the user opens Settings, waits for the output to finish, then closes Settings
- **THEN** the terminal shows all of that output, and the tab and pane that were active before are active again

#### Scenario: Host lost while Settings is open

- **WHEN** Settings is open with an edited profile form and the host connection is lost
- **THEN** Settings stays open, the form keeps the edits, Save is disabled with the reason that the host is not connected, and the workbench shows host lost as it does today

#### Scenario: Recovery without the usual footer

- **WHEN** the 820 by 430 editor loses its host and restart is available
- **THEN** it shows the loss and offers Restart host without closing the draft, and unresolved cleanup when present still opens its list

## ADDED Requirements

### Requirement: Settings follows the approved window and navigation drawing

Settings SHALL match s2 and s5 of `design/profile-settings/index.html` at `c1a7ab1`, including layout, spacing, marks, wording, type and colour, with the item 588 exceptions below and in desktop-appearance. The menu SHALL offer Agents and Back to workbench. The highlighted gear and outlined Close SHALL close Settings through the same discard check as Esc. Agents SHALL use that check to return to the list or cancel a picker-bound add without launching.

#### Scenario: Agents overview at 1100 by 660

- **WHEN** Settings opens at Agents at the s2 size and normal text scale
- **THEN** the 210 px left column has a serif Settings heading, inset highlighted Agents with an accent line, and bottom Back to workbench with a left arrow and Esc hint
- **AND** the main pane starts with a serif Agents heading and outlined cross and Close at right, without another header across the window
- **AND** the 24 px footer groups the connection dot, Host connected and negotiated Protocol version at left when connected, without a path, host version or second gear

#### Scenario: Compact editor navigation

- **WHEN** the user edits Codex at 820 by 430
- **THEN** the sidebar is 150 px with Settings and selected Agents, the content starts with `Agents › Codex` opposite Close, and no bottom Back link or routine footer takes space
- **AND** the menu still offers Back to workbench

#### Scenario: Keep editing after a navigation attempt

- **WHEN** the user changes a field then chooses the gear, Close, Back to workbench or Agents and picks Keep editing
- **THEN** the same editor retains the changed value, the stored profile stays unchanged and the Settings caption remains

#### Scenario: Resize during editing

- **WHEN** the user resizes a dirty editor across 720 px and back, or increases text size
- **THEN** the same edits and selection survive, the section menu replaces the list below 720 px, and every field, action and error stays reachable without overlapping another control

### Requirement: The permissions card explains each agent's result

The overview SHALL place a raised, rounded card above Runtime profiles. It SHALL show Permissions for all agents opposite the outlined level selector, the explanation from s2, and the outcome for each supported agent at the stored level, independent of profile overrides. Full access SHALL use the warning colour wherever Settings displays that level.

#### Scenario: All three agents accept edits

- **WHEN** the stored level is Accept edits, Codex settings are negotiated and an OMP profile overrides it with Full access
- **THEN** the card shows Accept edits for Claude Code, OMP and Codex and says `What an agent may do without asking. A profile can set its own level instead.`
- **AND** the OMP row shows Full access in the warning colour

#### Scenario: The host cannot apply the selected level to every agent

- **WHEN** the stored level is Approve for me and Codex settings were not negotiated
- **THEN** the card shows Claude Code using Approve for me, OMP using Accept edits instead and Codex using its own config

### Requirement: Runtime profiles show command and settings beside their actions

The overview SHALL match s2's divided groups with the default at right. A supported row SHALL show the name and short command above Model, Effort and Permissions, followed at right by applicable badges and actions. It SHALL distinguish inherited, explicit, substituted and unapplied settings. Shortening a command for display SHALL NOT change launch data. Only an empty supported group SHALL have a group Add link. One Add profile button SHALL follow the groups.

#### Scenario: Drawn overview with negotiated Codex

- **WHEN** s2 shows the three detected defaults, the custom `claude-opus-long` and an edited OMP default at normal scale
- **THEN** all four rows and Add profile fit without scrolling, the built-ins show `claude`, `codex` and `omp` rather than absolute paths, and the copied `claude-opus-long` row shows `claude` rather than the adapter's Node executable, with `opus`, `high` and `Ask`
- **AND** unset applied values say `Model agent default` and `Effort default`, inherited permissions say `all agents` with the effective level, and the negotiated Codex row does not claim its config decides
- **AND** default badges are amber, only edited built-ins show changed and Reset, and the custom non-default shows outlined Start followed by Set default, Edit, Copy and Remove

#### Scenario: Unsupported or missing profiles

- **WHEN** a supported group has no detected or custom profile, another kind is unsupported and an undetected built-in has retained edits
- **THEN** the empty supported group offers installation help and its Add action, a missing default is named, the unsupported group has no Start, and the retained entry explains why it cannot run and offers only Reset

#### Scenario: Long or blocked row

- **WHEN** a profile has a long name, a long model or a managed argument conflict
- **THEN** its full values and conflict reason are available, actions remain reachable, and no enabled Start bypasses the conflict

### Requirement: Profile controls line up beside their labels

All profile editors SHALL follow the s5 grid with separate labels, compact controls, a breadcrumb and Close. At 820 by 430 with normal text, the reference Codex editor SHALL show Name, Command, Model, Reasoning effort, Permissions and Arguments in that order without scrolling. The editor SHALL retain the full command, detected arguments, Environment, default choice and applicable copy, cancel and save actions. Only a changeable kind needs a selector.

#### Scenario: Negotiated Codex at the drawing size

- **WHEN** the user opens the detected Codex default at 820 by 430, with no reported models, medium effort and inherited Accept edits
- **THEN** Model accepts text, Reasoning effort shows `medium` and Permissions shows `Follow all agents (Accept edits)` beside their labels, with no inactive config note
- **AND** the full command can be edited, detected `app-server` is read-only and distinct from additional Arguments, and the user can reach Environment, the checked disabled default choice, Copy as new profile, Cancel and Save

#### Scenario: The host lacks Codex settings

- **WHEN** the user edits Codex without negotiated settings
- **THEN** the same three controls are disabled with `From your Codex config` and a reason, without disabling the editable launch fields

#### Scenario: Reported models and a refused save

- **WHEN** the user picks Other... from the reported models, enters a custom value and the host refuses the Environment field on save
- **THEN** the form retains the custom value and shows the reason beside Environment, reachable by scrolling without hiding the label or Save
