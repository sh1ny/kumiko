# Spec Delta

## Purpose

Provide a project-optional desktop workbench whose personal working sets combine full working views, terminals, and contextual tools without constraining work to one layout.

## ADDED Requirements

### Requirement: The workbench separates navigation working views and contextual tools
Kumiko SHALL provide a title-bar mode switch; a left pane with quick links above the checkout rows; a central area with the selected row's surface, a checkout's or a folder row's; and a right panel for that row. A mode or quick link SHALL appear only once it is built, never disabled; a built but empty one SHALL stay. Below 1440 px the right panel's tabs SHALL become an icon strip. Contextual tools MUST NOT replace full views with cramped sidebar editors. Source: D59.

#### Scenario: Navigate and inspect contextual work
- **WHEN** a user selects a project checkout in Projects mode in a window at least 1440 px wide
- **THEN** the left pane identifies the project and checkout under the built quick links, the centre shows that checkout's surface, and the right panel's tabs show its changes, files and sessions.

#### Scenario: Navigate to a folder row
- **WHEN** a user selects a folder row under a checkout in Projects mode
- **THEN** the centre shows the folder row's own surface, not the containing checkout's, and the right panel shows the folder row's files and sessions with the containing checkout's changes.

#### Scenario: A mode is not built yet
- **WHEN** the build has Projects and Agents modes but not Planning
- **THEN** the switch shows only Projects and Agents, with no disabled or "coming soon" Planning segment.

#### Scenario: A built mode is empty
- **WHEN** the last waiting request in Needs you is answered
- **THEN** Agents stays in the switch and its quick link stays, and Agents mode shows that nothing waits.

#### Scenario: Narrow window
- **WHEN** the window is narrower than 1440 px and the right panel is open
- **THEN** the right panel shows an icon strip, and choosing an icon opens that one panel for the selected row, a checkout or a folder row.

#### Scenario: Hide the right panel in a narrow window
- **WHEN** the window is narrower than 1440 px and the user hides the right panel
- **THEN** the panel and its icon strip both hide, the centre gains that space, and a Panel button in the centre reopens the panel with its strip.

#### Scenario: A tool selection needs a full editor
- **WHEN** a user opens a task, document, file, or other editable work object from a contextual tool
- **THEN** its full working view opens in the central area rather than requiring editing inside the sidebar.

### Requirement: Notifications remains reachable without sidebars
Kumiko SHALL provide a small, accessible, labeled Notifications button in the global top bar, reachable with either or both sidebars hidden. It SHALL open one newest-first panel of the user's attention notifications, including dismissed and handled records, without requiring a project or replacing the current session.

#### Scenario: Open Notifications with both sidebars collapsed
- **WHEN** a user hides both sidebars while working in Personal and activates the top-bar Notifications button by keyboard
- **THEN** the newest-first panel opens with its accessible label and the current session unchanged.

#### Scenario: No notification is currently active
- **WHEN** all retained notifications are dismissed or have handled sources
- **THEN** the button still opens their history rather than becoming unreachable or requiring an active Needs attention item.

### Requirement: Notifications and Needs attention use the same records
The panel SHALL distinguish source pending/handled, notification dismissed, and seen/unseen independently; identify source type, project or Personal context, session, and task when applicable within authorized in-app views; and open each row's exact source without authorizing action. Needs attention and its count SHALL be the active undismissed pending subset of these same records, not a separate inbox.

#### Scenario: Inspect a dismissed but pending approval
- **WHEN** a user dismisses an approval notification while its source still awaits a decision
- **THEN** the panel shows it as dismissed and pending with its seen state and source context, while Needs attention and its count exclude it without claiming all waiting requests are handled.

#### Scenario: Open a handled notification row
- **WHEN** a user selects a handled notification in the panel
- **THEN** its exact source opens under current access rules without sending an answer, approval, denial, or review decision.

#### Scenario: Retained context is no longer authorized
- **WHEN** a retained notification refers to a shared source the user can no longer access
- **THEN** the panel does not reveal restricted project, session, task, or source details and cannot bypass source authorization.

### Requirement: Agent status is readable and independent of notification dismissal
Agent tabs or headers and the Sessions list SHALL persistently show readable icon-and-text states where reported by the runtime: Running, Idle, Waiting for your answer, Waiting for approval, Failed, or Disconnected — status unknown. Dismissal MUST NOT change agent state. Review requested SHALL be a separate indicator, not an inferred Idle or waiting state. Unsupported terminal CLIs MUST NOT imply richer status detection.

#### Scenario: Dismiss an approval while the agent waits
- **WHEN** the runtime reports Waiting for approval and the user dismisses its notification
- **THEN** the agent tab or header and Sessions list retain the readable waiting state rather than switching to Idle or hiding the wait.

#### Scenario: Review is requested during running work
- **WHEN** a supported runtime reports Running while its session has an explicit review request
- **THEN** both agent surfaces show Running with a separate Review requested indicator rather than treating review as an inferred idle or waiting state.

#### Scenario: A runtime connection is lost
- **WHEN** an agent's runtime connection is lost and its current state cannot be determined
- **THEN** both surfaces show Disconnected — status unknown rather than retaining stale Running or claiming Idle.

#### Scenario: A terminal CLI has no structured status support
- **WHEN** a terminal-native CLI provides no supported structured agent state
- **THEN** Kumiko preserves basic terminal use, identifies agent status as unavailable, and does not infer waiting, failure, or review readiness from ordinary terminal activity.

### Requirement: Full working views use the central area
Kumiko SHALL support chat, real terminals, files, diffs, task details, planning, and project documents as full central tabs. Creation and editing SHALL use these full working views rather than being confined to navigation or contextual sidebars.

#### Scenario: Create and edit project work
- **WHEN** a user creates a task or opens a project document for editing
- **THEN** the creation or editing view occupies a full central tab.

#### Scenario: A sidebar cannot fit a working view
- **WHEN** a contextual selector identifies a diff or planning view needing substantial working space
- **THEN** Kumiko opens the view centrally without requiring the user to expand the sidebar into an editor.

### Requirement: Task details organize content and properties within the task tab
Kumiko SHALL identify the project, task, and applicable parent in a full task-detail tab. Description with Markdown source/preview, acceptance criteria, direct subtasks, linked work, discussion, and change history SHALL occupy the task view, with compact properties inside that view rather than replacing the application-wide contextual sidebar. The view SHALL provide task-link copying and watching.

#### Scenario: Inspect a task alongside an agent conversation
- **WHEN** a user opens a task beside an agent chat in a wide enough pane
- **THEN** its main content has most of the task-view space, status, assignee, type, priority, labels, dates, and applicable planning/custom properties appear in a compact internal column, and the task does not require launching an agent.

#### Scenario: Task is nested within other work
- **WHEN** a user opens a nested task with children of its own
- **THEN** the header identifies its navigable parent and the subtask section exposes only direct children with their own statuses and assignees, not an expanded descendant tree.

### Requirement: Task views adapt to pane width and enabled features
Kumiko SHALL stack task properties above content in a narrow pane rather than squeeze the description into an unusable column. Disabled optional feature sections and properties MUST be absent rather than empty mandatory steps. Task details and creation SHALL remain full central views using the same content/property organization.

#### Scenario: Narrow the task pane beside other work
- **WHEN** a user narrows a task-detail pane while keeping another working view alongside it
- **THEN** properties stack above the task content without moving task editing into the application-wide right sidebar.

#### Scenario: Create work in a Tasks-only project
- **WHEN** a user opens New task in a project whose optional planning features are disabled
- **THEN** the central creation view offers its title, description, and applicable properties without empty cycle, milestone, estimate, or other disabled sections.

### Requirement: Contextual tools preserve their project and workspace scopes
Changes and branch PRs SHALL follow the selected checkout (a folder row's containing checkout) and its repository and host; Files SHALL follow the selected row. Tasks SHALL default to the selected project, in Planning to the selected plan, and to all projects in Agents mode and from Scratch or a folder project in Projects mode; each mode SHALL keep its widened or default scope. Selection MUST NOT retarget sessions or show another checkout's state as the selected checkout's. Source: D57, D63.

#### Scenario: Select another checkout
- **WHEN** a user selects a different checkout and opens Changes, Files or branch PRs
- **THEN** the right panel identifies and displays that checkout's repository and host context without changing any session's identity.

#### Scenario: Multiple checkouts belong to one project
- **WHEN** the selected checkout changes within a project while the Tasks view is open
- **THEN** Tasks keeps its current scope: that project when narrowed, or all projects when the user widened it, and never becomes only the newly selected checkout's task list.

#### Scenario: A plan lists several projects
- **WHEN** a user who has not widened Planning Tasks opens it with a plan selected that lists two projects
- **THEN** Tasks shows the GitHub records of both listed projects and none from projects the plan does not list.

#### Scenario: Two plans list the same project
- **WHEN** two plans list the same project and a user opens one plan's Tasks without widening it
- **THEN** Tasks shows GitHub records from that project and only the local tasks this plan owns, not the other plan's local tasks.

#### Scenario: A widened scope is remembered per mode
- **WHEN** a user widens Planning Tasks to all projects, leaves it, and opens it again
- **THEN** Tasks shows all projects, marks the scope as widened and offers to narrow it back to the plan's projects, while Projects-mode Tasks keeps its own scope.

### Requirement: A Tasks-only project provides complete basic task use
Kumiko SHALL support a project with Tasks enabled and all other planning features disabled. Its basic task list and full task detail SHALL remain usable without enabling boards, timelines, calendars, milestones, roadmaps, cycles, dashboards, documents, notes, estimates, or time logging.

#### Scenario: Use a Tasks-only project
- **WHEN** a project enables only Tasks among its planning features
- **THEN** authorized users can find tasks in its basic list and create, open, and edit full task details without enabling another planning feature.

#### Scenario: No cycle or dashboard is wanted
- **WHEN** a user manages tasks without enabling cycles, roadmaps, or task dashboards
- **THEN** Kumiko does not require those features or fabricate their records to support basic task use.

### Requirement: Tasks has a full central view and compact contextual entry point
Kumiko SHALL provide a full central Tasks main view, with the Tasks quick link at the top of the left pane as its entry point (D59). List SHALL be the basic default; Board, Timeline, and Calendar SHALL appear only when enabled. The main-view toolbar SHALL offer search, filters, grouping, sorting, visible fields, and saved-view controls without making optional views prerequisites for task use.

#### Scenario: Open the main Tasks view
- **WHEN** a user follows the Tasks quick link in a Tasks-only project
- **THEN** a full central List opens with its toolbar, without Board, Timeline, or Calendar choices.

#### Scenario: An optional view is disabled
- **WHEN** a project disables Board while List and Timeline remain available
- **THEN** Board disappears from the view choices without removing basic List access or enabling another view.

### Requirement: Saved-view controls distinguish personal use from project publishing
Saved-view controls SHALL distinguish personal/project scope, save personally by default, and expose explicit permission-controlled publication. Temporary toolbar changes SHALL visibly mark the working view modified without replacing a saved definition until explicit update. Users SHALL be able to make independent personal copies. Opening or choosing a default view SHALL affect only personal navigation; deleting a view MUST NOT delete tasks.

#### Scenario: Keep a personal variation of a project view
- **WHEN** a user changes a project view's filters and saves an independent personal copy
- **THEN** the original project definition remains unchanged and the copy is identified as personal.

#### Scenario: Publish a saved view to the project
- **WHEN** a user with permission explicitly publishes a saved view to the project
- **THEN** the controls identify its project scope without treating ordinary opening or default selection as publishing.

#### Scenario: An unprivileged user changes a shared view's toolbar
- **WHEN** a user without project-publishing permission changes a project view's grouping or visible fields
- **THEN** the temporary display can change without rewriting the project definition or offering unauthorized publishing.

### Requirement: Task lists show matching records and open full details
List SHALL show matching tasks as flat rows, including matching subtasks without matching ancestors, with identity/title, status, assignee, applicable dates, and descendant warnings. A task click SHALL open full detail; Open beside SHALL keep List visible alongside detail, reusing an existing detail view when applicable. Empty states SHALL distinguish no project tasks from no filter matches.

#### Scenario: A subtask matches without its parent
- **WHEN** a search matches a nested task but not its parent
- **THEN** the matching task appears as a flat row and clicking it opens the same full task detail, without an expanded ancestor tree.

#### Scenario: Inspect work beside the list
- **WHEN** a user chooses Open beside for a task not already open
- **THEN** its full detail opens alongside the list rather than replacing the list or using a sidebar editor.

#### Scenario: Existing detail is not beside the list
- **WHEN** a user chooses Open beside for a task whose detail is already open elsewhere
- **THEN** the existing detail view is arranged beside the still-visible List rather than merely focusing it elsewhere or creating a duplicate.

#### Scenario: Filters hide existing tasks
- **WHEN** tasks exist but none match the current search and filters
- **THEN** List explains that there are no matches and offers adjustment of the query, rather than claiming the project has no tasks.

#### Scenario: The project has no tasks
- **WHEN** an authorized user opens List for a project with no tasks
- **THEN** the empty state identifies the absence of tasks and offers task creation rather than reporting a filter mismatch.

### Requirement: Inline task properties save committed edits visibly
Kumiko SHALL save inline task-property changes on explicit edit commit, while description and other prose editing remain in task detail. Hovering or canceling an edit MUST NOT save it. A failed property save SHALL visibly remain unsaved with the intended value retained; the UI MUST NOT present that intended value as successfully persisted.

#### Scenario: Commit an inline assignee change
- **WHEN** a user selects an assignee and commits the inline edit
- **THEN** Kumiko saves that property while prose editing remains available in full task detail.

#### Scenario: A property save fails
- **WHEN** a committed inline priority change cannot be saved
- **THEN** the intended priority remains visibly unsaved with the failure identified, rather than disappearing or being shown as persisted.

#### Scenario: Cancel an inline edit
- **WHEN** a user changes an inline property selection but cancels before committing
- **THEN** the stored property remains unchanged.

### Requirement: Board shows compact flat cards in project status columns
Board SHALL use the project's configured status columns and order. Compact cards SHALL show ID, title, assignee, priority, due date when present, and unfinished-descendant warnings, without descriptions by default. Matching subtasks SHALL be flat cards. Column counts SHALL count matching task records, not hidden hierarchy. Narrow panes SHALL permit horizontal scrolling rather than lose columns.

#### Scenario: Review matching parent and child work
- **WHEN** both a parent and its subtask match the Board filters
- **THEN** each appears as its own card in its status column, counts include both records, and unfinished-descendant warnings remain visible where applicable.

#### Scenario: Board is narrower than its columns
- **WHEN** a pane cannot show every configured status column at once
- **THEN** horizontal scrolling reaches the remaining columns in project order without hiding them or expanding cards into descriptions.

### Requirement: Board status changes require a committed action
Board SHALL save a dragged task's status only on drop into a status column and offer a keyboard-accessible status picker as an alternative. Hovering or canceling a drag MUST NOT change status. Failed status saves SHALL visibly retain the intended change as unsaved. Column New task SHALL preselect that column's status but create no record until explicit Create.

#### Scenario: Drop a card into another status
- **WHEN** a user drops a card into another status column or commits that status through the keyboard-accessible picker
- **THEN** Kumiko saves the selected status rather than requiring drag and drop.

#### Scenario: Hover and cancel a drag
- **WHEN** a user drags a card over another column and cancels without dropping
- **THEN** the task's status remains unchanged.

#### Scenario: A dropped change fails to save
- **WHEN** a status save after dropping a card fails
- **THEN** Board identifies the failure and retains the intended status as visibly unsaved rather than reporting a successful move.

#### Scenario: Start task creation from a column
- **WHEN** a user chooses New task in a status column and then cancels creation
- **THEN** the creation view had that status preselected but no task record is created without explicit Create.

### Requirement: Timeline distinguishes dated and unscheduled tasks
Timeline SHALL show a date bar for tasks with start and due dates, a due-date marker for due-only tasks, and an Unscheduled area for undated tasks. Entries SHALL retain task identity and open the same full task detail as List. The view MUST NOT imply a date range for a task whose only date is its due date.

#### Scenario: Review mixed scheduling information
- **WHEN** matching tasks include start-and-due, due-only, and undated records
- **THEN** Timeline shows date bars, due markers, and Unscheduled entries respectively, with each entry opening its task detail.

#### Scenario: A task has only a due date
- **WHEN** a user inspects a due-only task in Timeline
- **THEN** it has a due marker rather than a fabricated start date or duration.

### Requirement: Timeline date edits require commitment without automatic scheduling
Timeline SHALL save dates only after a committed move, resize, or date-picker edit, with a date-picker alternative to pointer manipulation. Canceled gestures MUST leave dates unchanged; failed saves SHALL retain intended dates as visibly unsaved. Edits MUST NOT automatically schedule dependencies, subtasks, or parents.

#### Scenario: Commit a timeline date change
- **WHEN** a user commits a bar move, resize, or date-picker change
- **THEN** the task's chosen dates are saved without automatically changing dependency, subtask, or parent schedules.

#### Scenario: Cancel a timeline gesture
- **WHEN** a user previews a bar move or resize but cancels before committing
- **THEN** no task dates change.

#### Scenario: Timeline dates cannot be saved
- **WHEN** a committed date change fails to save
- **THEN** the intended dates remain visibly unsaved with the failure identified, not presented as persisted.

### Requirement: Calendar presents enabled dated work as work rather than meetings
Calendar SHALL initially show a month with Previous, Next, Today, and filter controls. Task and milestone entries SHALL show identity, title, and status rather than meeting times; enabled cycles SHALL appear as date bands. Disabled sources SHALL disappear. Calendar MUST NOT require external accounts or create event copies of its source records.

#### Scenario: Browse a project's dated work
- **WHEN** a user opens Calendar with dated tasks, milestones, and cycles enabled
- **THEN** the initial month exposes Previous, Next, Today, and filters, task and milestone identities, titles and statuses, and cycle date bands without meeting times or an external account.

#### Scenario: A calendar source is disabled
- **WHEN** a project disables its task source while an enabled milestone source keeps Calendar available
- **THEN** task entries disappear and milestone entries remain, without retained task-event copies.

### Requirement: Calendar overflow and creation preserve source identity
Calendar SHALL show a crowded day's remaining-entry count and let the user open those remaining entries. Opening an entry SHALL open the same source detail used elsewhere. A day's New task action SHALL preselect that due date and require explicit Create before creating a task; the action SHALL be absent when Tasks is disabled.

#### Scenario: Open work on a crowded day
- **WHEN** a day has more entries than can be displayed and a user opens its remaining-entry count
- **THEN** the remaining entries become accessible and selecting a task or milestone opens its existing source detail.

#### Scenario: Cancel date-prefilled task creation
- **WHEN** a user selects a day's New task and then cancels
- **THEN** that due date was preselected but no task or copied calendar event is created without explicit Create.

### Requirement: Milestone detail puts outcomes before task progress
Milestone full detail SHALL lead with outcome and acceptance criteria, show linked tasks with status, assignee, dates, blockers, and unfinished-descendant warnings, and make those tasks clickable. It SHALL expose linked documents when enabled, discussion, and closure assessment. Task progress SHALL be displayed separately from milestone status rather than substituting a percentage for outcome assessment.

#### Scenario: Inspect a milestone's deliverable
- **WHEN** a user opens milestone detail with linked tasks and documents enabled
- **THEN** outcome and criteria appear first, linked task properties and warnings are visible, tasks open their full details, and documents, discussion, and closure assessment are accessible.

#### Scenario: Task completion does not settle the outcome
- **WHEN** all included tasks are completed but milestone acceptance remains unmet
- **THEN** detail shows task progress separately and does not present that percentage as a successful closure assessment.

### Requirement: Milestone closure remains assessable after work moves
Milestone detail SHALL show closure assessment independently of task percentage and allow closure with deferred, unfinished, or canceled work without automatically changing tasks. Historical closure assessment and prior milestone association SHALL remain accessible after deferred work moves. Closing MUST NOT freeze the displayed percentage or force it to 100%.

#### Scenario: Review deferred work after a move
- **WHEN** deferred work is moved from a closed milestone to a later milestone
- **THEN** the closed milestone's historical assessment and the task's prior association remain accessible rather than being erased by its current placement.

#### Scenario: Close with unfinished work
- **WHEN** a user closes a milestone while linked work remains unfinished, deferred, or canceled
- **THEN** its assessment records the closure without automatically completing, canceling, moving, or otherwise changing those tasks.

### Requirement: Roadmap presents milestones and explicitly placed Later work
Roadmap SHALL show milestone-by-milestone status, task-completion percentage with numerator and denominator, and date-only target when present. Milestones and shown tasks SHALL open their details. A Later list SHALL show explicitly placed work with explicit move and remove actions; it MUST NOT dump all tasks lacking roadmap placement or make placement necessary for task existence or workflow.

#### Scenario: Drill down from the roadmap
- **WHEN** a user reviews milestone progress and selects a milestone or shown task
- **THEN** its full detail opens, with roadmap progress expressed by status, percentage, numerator and denominator, and any date-only target.

#### Scenario: Remove work from Later
- **WHEN** a user explicitly removes a task from Later while other tasks have never been placed on the roadmap
- **THEN** the task loses that roadmap placement without deletion or workflow change, and never-placed tasks are not automatically added to Later.

### Requirement: Milestone progress controls expose excluded work consistently
Roadmap and milestone detail SHALL offer deferred/canceled-work inclusion controls, show included completed/total counts and deferred, canceled, and excluded-work counts, and synchronize that percentage setting. Only these inclusion controls SHALL change the agreed completion denominator, not arbitrary text filters. Toggles SHALL apply to closed milestones without changing task data, milestone status, or outcome.

#### Scenario: Toggle deferred work on a Done milestone
- **WHEN** a Done milestone has ten tasks, eight completed and two deferred, and the user includes then excludes deferred work
- **THEN** overview and detail show 80% (8/10) with deferred rows included, then 100% (8/8) with those rows hidden and the two exclusions indicated, while the milestone remains Done.

#### Scenario: Include canceled work in progress
- **WHEN** a user changes canceled-work inclusion in milestone detail
- **THEN** roadmap uses the same setting, reflects included actual completed tasks in its counts and percentage, identifies excluded work, and does not change task statuses or milestone outcome.

#### Scenario: A search hides unfinished tasks
- **WHEN** a text filter hides unfinished linked tasks without changing deferred/canceled inclusion
- **THEN** displayed matching records may change but the milestone's agreed completion denominator does not shrink to imply completion.

### Requirement: Projects can select optional planning features independently
Kumiko SHALL let authorized users configure optional task views, subtasks and checklists, milestones and roadmaps, cycles, calendars, task dashboards and statistics, documents and notes, estimates, and time logging, subject to prerequisites. Estimates and time logging SHALL be independently optional. Documents and notes MUST NOT require Tasks.

#### Scenario: Use project notes without tasks
- **WHEN** a project enables documents or notes while Tasks is disabled
- **THEN** authorized users can use that enabled content feature without enabling task planning.

#### Scenario: Estimate without logging time
- **WHEN** a project enables estimates but leaves time logging disabled, or enables time logging without estimates
- **THEN** the enabled feature remains usable without requiring the other.

### Requirement: Planning features enforce their work prerequisites
Task boards, tables, timelines and other optional task views, subtasks and checklists, cycles, estimates, time logging, and task dashboards and statistics SHALL require Tasks. Calendar SHALL require an enabled dated work source, such as tasks, milestones, or cycles. A feature MUST NOT be active without its prerequisites or silently enable them.

#### Scenario: Enable a calendar over milestones
- **WHEN** a project has enabled dated milestones but no Tasks
- **THEN** its internal calendar can show those milestones without requiring Tasks or an external calendar account.

#### Scenario: Tasks is unavailable to a dependent feature
- **WHEN** an authorized user attempts to enable task dashboards, cycles, or another Tasks-dependent feature while Tasks is disabled
- **THEN** Kumiko explains the Tasks prerequisite and does not activate the feature or silently enable Tasks.

#### Scenario: Calendar has no enabled dated source
- **WHEN** a project has no enabled dated work source and a user attempts to enable Calendar
- **THEN** Kumiko explains the missing prerequisite rather than activating an empty feature backed by a disabled source.

### Requirement: Disabled features are inactive without losing their data
Disabling a project feature SHALL hide its entry points and make existing feature views inactive. Kumiko MUST reject disabled-feature reads and changes through application APIs and agent tools, not just hide controls. Disabling MUST NOT delete retained feature data; re-enabling SHALL restore its availability subject to current permissions and required server connectivity.

#### Scenario: Re-enable retained planning work
- **WHEN** an authorized user re-enables a previously disabled feature with retained records and its prerequisites available
- **THEN** those records become available again subject to current access and required server connectivity, without recreation or an implied access grant.

#### Scenario: An agent bypasses hidden navigation
- **WHEN** an API caller or agent tool attempts to query or change records belonging to a disabled project feature
- **THEN** Kumiko rejects the disabled-feature operation even if the caller previously accessed it, and retained records remain unchanged.

#### Scenario: A saved layout references a disabled feature
- **WHEN** a user returns to an open or restored view whose project feature is now disabled
- **THEN** the view is inactive with the disabled state explained rather than making the feature usable through saved navigation.

### Requirement: Disabling prerequisites requires explicit dependent confirmation
Before disabling a prerequisite, Kumiko SHALL identify affected enabled dependent features and explain that they must also become inactive. It MUST require explicit confirmation covering those dependent features before disabling them together. Cancellation SHALL leave their enabled states and data unchanged; no feature change SHALL silently cascade or delete data.

#### Scenario: Disable Tasks with task dashboards active
- **WHEN** an authorized user requests disabling Tasks while task dashboards and cycles are enabled
- **THEN** Kumiko identifies those dependents and disables them with Tasks only after explicit confirmation covering all affected features, preserving their data.

#### Scenario: Cancel a prerequisite change
- **WHEN** a user declines confirmation to disable dependent features
- **THEN** the prerequisite and its dependents retain their prior enabled states and records rather than being partially or implicitly disabled.

#### Scenario: Calendar retains another valid source
- **WHEN** Tasks is disabled but Calendar still has an enabled dated milestone source
- **THEN** Calendar need not be disabled and cannot use the disabled task source.

### Requirement: Feature switches do not replace access or personal work
Enabling a feature MUST NOT grant access to its project, records, sessions, or operations. Disabling project Tasks or optional planning features MUST NOT disable Personal or private chats, agent sessions, terminals, private usage, or Needs attention. Existing project access, server-required shared work, and owner-local privacy rules SHALL continue to apply.

#### Scenario: Private work continues without project Tasks
- **WHEN** Tasks is disabled for a project associated with a user's private chat, terminal, or agent session
- **THEN** that private work, private usage, and owner-local Needs attention remain available without requiring Tasks or changing the session's context or privacy.

#### Scenario: Feature enabling does not grant membership
- **WHEN** an authorized configurator enables a planning feature containing restricted records
- **THEN** only users already entitled to access those records can use them, and the switch grants no membership, record access, or operational authority.

### Requirement: Tabs contain panes and rearranging preserves sessions
Kumiko SHALL show central tabs between the sidebars. Each tab SHALL hold horizontal and vertical splits of panes, each hosting one view of any supported type; a one-pane tab gives its view the whole central area. Panes SHALL move into their own tabs and tabs into splits; a tab MUST hold panes of only its own surface (D56). Moving a view or changing the split arrangement MUST preserve its associated session, workspace, and host and never replace or retarget it. Source: 2026-10-30, D56.

#### Scenario: A tab outside any checkout
- **WHEN** a user opens a terminal in Scratch or a chat with a personal agent
- **THEN** its tab belongs to no checkout and needs none, and the one-checkout rule does not apply to it.

#### Scenario: Move a pane into its own tab
- **WHEN** a user moves an existing chat or terminal pane out of a split into its own tab
- **THEN** that same view fills the new tab with its existing session, workspace, and host unchanged.

#### Scenario: Mix view types in one tab
- **WHEN** a user places a chat view in a pane beside a terminal of the same surface in one tab
- **THEN** both views share the tab, each keeps its own session, workspace, and host, and either can later fill a tab of its own.

#### Scenario: Refuse a move across checkouts
- **WHEN** a user tries to move a pane or tab into a split in another checkout's surface
- **THEN** Kumiko refuses the move and says a tab holds one checkout's panes, and neither pane changes its checkout, session, workspace, or host.

#### Scenario: Refuse a move between a checkout and its folder row
- **WHEN** a user tries to move a pane from a checkout's surface into a split in one of its folder rows' surfaces, or the other way
- **THEN** Kumiko refuses the move, and neither pane changes its surface, session, workspace, or host.

#### Scenario: Rearrange a running terminal
- **WHEN** a terminal has a running process while its pane, tab, or split is rearranged
- **THEN** the process remains attached to the same terminal session without being stopped or relaunched.

#### Scenario: Close one pane of a split
- **WHEN** a user closes one pane of a split
- **THEN** its sibling takes the freed space, and no empty pane remains.

### Requirement: The tab strip provides a labeled click launcher
The central tab strip SHALL provide a visible + control, also with no tab open, opening a readable, labeled click menu of supported view types. With no tab open, the central area SHALL show a short empty state with a prominent New terminal action. A new view SHALL open in a new tab, inheriting the project, workspace, and host context selected in navigation. Hover MUST NOT be required to discover or activate the menu. Source: user decisions 2026-10-30, replacing the per-group launcher.

#### Scenario: Open a new view in a new tab
- **WHEN** a user with a workspace selected clicks the tab strip's + control and selects a supported new terminal or chat view
- **THEN** the labeled menu opens by click and the new view opens in a new tab with the applicable project, workspace, and host inherited.

#### Scenario: No tab is open
- **WHEN** the user has closed every tab
- **THEN** the central area shows a short empty state with a prominent New terminal action and its shortcut, the tab strip's + control still offers the labeled choices, and no empty pane is shown.

#### Scenario: Launcher is used without hovering
- **WHEN** a user clicks the tab strip's + control without first hovering over it
- **THEN** the same labeled choices are available without requiring a hover-only submenu or discovery step.

### Requirement: New views start in the selected row's own folder
A new terminal or coding chat opened from a folder row SHALL start in the row's saved folder, and Kumiko's Changes panel and Git tools SHALL use the containing checkout. A terminal opened in Scratch SHALL start in Scratch's own folder. A terminal profile's working directory SHALL override a terminal's starting folder, and a shell runs the Git commands typed in it in its own working directory. Source: D56, D57.

#### Scenario: Open a new view from a folder row
- **WHEN** a user with a folder row selected opens a new terminal or coding chat, with a terminal profile that sets no working directory
- **THEN** it starts in the folder row's saved folder, not the containing checkout's root, and Kumiko's Changes panel shows the containing checkout's Git state.

#### Scenario: A terminal profile sets its own working directory
- **WHEN** a user with a folder row selected opens a new terminal whose profile sets a working directory
- **THEN** the shell starts in the profile's directory, and a coding chat opened from the same row still starts in the row's saved folder.

#### Scenario: Open a terminal in Scratch
- **WHEN** a user opens a new terminal in Scratch with a profile that sets no working directory
- **THEN** the shell starts in Scratch's folder, not the user's home directory.

### Requirement: Opening an existing item focuses it by default
Kumiko SHALL focus an already-open item rather than create another view of the same item by default, including when it is in a pane of another tab. This focus operation MUST NOT launch duplicate sessions or processes.

#### Scenario: Reopen an existing task
- **WHEN** a user selects a task already open in a pane of another central tab
- **THEN** Kumiko focuses that task's existing view by default.

#### Scenario: Select a running session again
- **WHEN** a user selects a chat or terminal session already represented by an open pane
- **THEN** Kumiko focuses the existing session view without launching another agent or terminal process.

### Requirement: Selecting a checkout shows its own surface
Each checkout (a project's main folder or one of its git worktrees) and each folder row (a saved folder inside a checkout) SHALL have its own surface: tab strip, active tab, split trees and right panel. A folder row is never a second worktree row (D56). Selecting a checkout or a folder row SHALL show its surface as the user left it. Selection MUST NOT stop processes, silently retarget existing terminals or chats, or launch duplicate work. Source: D57.

#### Scenario: Return to a checkout's work
- **WHEN** a user selects a checkout previously used with multiple tabs and splits, after working in another project
- **THEN** Kumiko shows that checkout's tabs, split arrangement, active tab and right panel tab as they were left.

#### Scenario: Return to a folder row's work
- **WHEN** a user selects a folder row previously used with multiple tabs, splits and a running terminal or chat, after working in another checkout
- **THEN** Kumiko shows that folder row's tabs, split arrangement, active tab and right panel tab as they were left, and the terminal or chat is still running in its original target, not restarted or duplicated.

#### Scenario: A saved subfolder survives migration as a folder row
- **WHEN** the saved workspaces before migration include a repository root and a folder inside it whose repository check resolves to that root, each with its own tabs and session targets
- **THEN** after migration the root is the project's main checkout and the folder is a folder row listed under it, named by its path relative to the root, each with its own tabs, panes and session targets
- **AND** the folder row shares the root's Git state and Changes, and no worktree row is added

#### Scenario: A saved subfolder whose root was never opened
- **WHEN** the saved workspaces before migration, or a folder picked with Open folder, include a folder inside a repository's main folder that was never opened
- **THEN** that main folder comes in as the project's main checkout with an empty surface, and the folder becomes its folder row with its own tabs, panes and session targets
- **AND** opening the main folder later selects that main checkout rather than adding a second one, and the folder row keeps its panes and session targets

#### Scenario: A saved subfolder of a linked worktree that was never opened
- **WHEN** the saved workspaces before migration, or a folder picked with Open folder, include a folder inside a linked worktree whose repository was never opened
- **THEN** the repository's main folder comes in as the project's main checkout and the worktree as its child row, both with empty surfaces, and the folder becomes a folder row under the worktree with its own tabs, panes and session targets
- **AND** opening the worktree later selects that worktree row rather than promoting it or adding a second one, and the folder row keeps its panes and session targets

#### Scenario: A saved subfolder of a linked worktree whose main checkout is already open
- **WHEN** a folder picked with Open folder is inside a linked worktree that was never opened, and that repository's main checkout is already open
- **THEN** Kumiko reuses the open main checkout, leaving its surface, tabs and panes as they are, adds the worktree as its child row with an empty surface, and makes the folder a folder row under the worktree.

#### Scenario: Migration with panes in a main checkout and a subfolder of its never-saved worktree
- **WHEN** the saved workspaces before migration include a repository's main folder with panes and a folder inside one of its linked worktrees with panes, and the worktree itself was never saved
- **THEN** the main folder becomes the main checkout and keeps its panes, the worktree comes in as its child row with an empty surface, and the folder becomes a folder row under the worktree with its own panes and session targets.

#### Scenario: A tab mixing a root and its saved subfolder splits by surface
- **WHEN** one saved tab before migration holds a pane bound to a repository root and a pane bound to a saved folder inside it that becomes a folder row
- **THEN** after migration the root's surface and the folder row's surface each have a tab holding only their own pane, and no pane is dropped, duplicated or rebound

#### Scenario: A saved nested repository stays its own project
- **WHEN** the saved workspaces before migration include a repository root and a submodule or other nested repository inside it, each with its own tabs and session targets
- **THEN** after migration the nested repository is a separate project with its own main checkout, Git state and Changes, each keeping its own tabs, panes and session targets
- **AND** no folder row is added under the containing root, and neither project's rows show or act on the other's repository

#### Scenario: Switch away from running work
- **WHEN** a user selects another checkout while the current one has running terminals or chats
- **THEN** the original sessions keep their checkouts and processes, they are not shown in the other checkout's tab strip, and selecting the other checkout does not duplicate them.

### Requirement: The right panel follows the selected checkout
The right panel (Changes, Files, Sessions) SHALL show the selected row, the checkout or folder row whose surface is in view. A worktree's panel MUST NOT show its parent's main checkout. When a folder row is selected, Changes SHALL show the containing checkout's Git state, Files SHALL show the row's saved folder, and Sessions SHALL show the folder row's own session bindings. Source: D5 as amended by D57, D56.

#### Scenario: Select a worktree
- **WHEN** a user selects a git worktree row under a project
- **THEN** the right panel shows that worktree's changes, files and sessions, and the project header line names the worktree's branch.

#### Scenario: Select a folder row
- **WHEN** a user selects a folder row under a checkout
- **THEN** Changes shows the containing checkout's Git state, Files shows only the row's saved folder, and Sessions shows only the sessions bound to the folder row, not the containing checkout's.

#### Scenario: Selected checkout becomes unavailable
- **WHEN** the selected worktree's folder is removed outside Kumiko
- **THEN** its surface and right panel show the checkout as unavailable rather than switching to another checkout's data.

### Requirement: Work outside projects lives in Scratch
Kumiko SHALL provide Scratch, listed under "Outside projects", for terminals and notes that belong to no project. Starting such work MUST NOT require a project, repository or team account. Scratch has no Git, plan or project Tasks; its Tasks quick link SHALL open Tasks for all projects. A first launch SHALL open Scratch, empty, with New terminal, unless a deep link names a destination. Source: D41, D57 (owner decisions, 2026-11-27).

#### Scenario: Start projectless daily work
- **WHEN** a user without a team account or any project opens Kumiko for the first time, with no deep link
- **THEN** Kumiko opens Scratch with nothing in it and offers New terminal, and a terminal opens there, starting in Scratch's folder, without creating a project or repository.

#### Scenario: First launch from a deep link
- **WHEN** a user opens Kumiko for the first time through a deep link that names a destination
- **THEN** Kumiko opens the destination the link names instead of Scratch, and Scratch stays available under "Outside projects".

#### Scenario: Scratch has no repository
- **WHEN** the user opens the right panel while Scratch is selected
- **THEN** no Changes tab is offered for it, and its terminals and notes remain usable.

#### Scenario: Tasks from Scratch shows all projects
- **WHEN** the user opens Tasks while Scratch is selected
- **THEN** Tasks lists every project's issues and pull requests, offers no narrower scope or widening control, and closes back to Scratch.

#### Scenario: Tasks in Agents mode shows all projects
- **WHEN** the user opens Tasks in Agents mode
- **THEN** Tasks lists every project's issues and pull requests, offers no narrower scope or widening control, and closes back to Agents mode.

#### Scenario: Tasks from a folder project without Git shows all projects
- **WHEN** the user opens Tasks while a project whose folder has no repository is selected
- **THEN** Tasks lists every project's issues and pull requests, offers no narrower scope or widening control, and closes back to that project; its Changes tab says the folder is not a repository.

### Requirement: Personal working layouts stay on the user's PC
Kumiko MUST keep personal tabs, split arrangements, selected tools, and the restoration state of each checkout, folder row and Scratch surface on the user's PC. These records MUST NOT be uploaded, synchronized, indexed, or exposed through the team server, including to administrators.

#### Scenario: Restore an owner's local layout
- **WHEN** the owner returns to a checkout, a folder row or Scratch on their PC
- **THEN** Kumiko can restore the owner-local layout without publishing that layout to the team server.

#### Scenario: Administrator requests another user's layout
- **WHEN** a team administrator requests another user's open tabs, splits, or surface restoration state through the team service
- **THEN** that personal state is not available from the team server.

### Requirement: App reopening restores the open layout and saved session identities
Kumiko SHALL preserve all open windows, tabs, panes, splits, and agent-session associations across app exit and reopening. Idle, saved work SHALL exit without unnecessary prompts. Reopening SHALL restore saved histories through supported original-session resume, not the same OS processes or task re-execution. Manually closed tabs MUST NOT return as open layout; unavailable history or resume MUST NOT be reported as successful.

#### Scenario: Return to the saved workbench tomorrow
- **WHEN** a user exits with saved files and idle agents, then reopens Kumiko
- **THEN** the same open windows, tabs, panes, splits, and original agent-session associations return without unnecessary exit prompts, live-process restoration, new conversations, or replay of the agents' original tasks.

#### Scenario: A manually closed tab is absent on reopening
- **WHEN** a user manually closes a tab before exiting and later reopens Kumiko
- **THEN** that tab is not automatically resurrected into the open layout, without treating its closure as deletion of saved agent history.

#### Scenario: An original agent session cannot resume
- **WHEN** a restored chat's saved history or original runtime/session resume is unavailable
- **THEN** Kumiko reports the limitation rather than claiming successful restoration or substituting a new conversation or rerunning its original task.

### Requirement: App exit resolves affected work per item
Kumiko SHALL offer per-item decisions for this user's affected active agents, terminal processes, and unsaved files before app exit. Cancel SHALL keep unresolved work intact, not undo completed saves or confirmed stops. Ordinary exit MUST wait for unresolved items, including failed Saves unless explicitly discarded, and MUST NOT stop the team server or other users' sessions.

#### Scenario: Resolve active work individually
- **WHEN** a user exits with a working agent, running terminal applications, and an unsaved file
- **THEN** Kumiko identifies each affected item, lets the user confirm stopping affected processes or cancel exit to keep them running, and offers Save, Don't Save, or Cancel for each unsaved file; exit completes only after all affected items are resolved.

#### Scenario: Cancel after resolving another item
- **WHEN** a user saves one file or confirms stopping one process, then cancels exit while other work remains unresolved
- **THEN** unresolved editors and running work remain intact and the app remains open, without claiming that the completed save or confirmed stop was rolled back.

#### Scenario: A Save fails during ordinary exit
- **WHEN** a requested file Save fails while resolving app exit
- **THEN** the app keeps the unsaved editor and content open, reports the failure, and does not complete ordinary exit unless the user later saves successfully or explicitly discards those edits.

#### Scenario: Other users have active work
- **WHEN** this user exits while a shared team server or another user's sessions are active
- **THEN** exit decisions affect only this user's affected sessions and do not terminate that server or the other user's work.

### Requirement: Bulk exit states process and file-discard consequences
Kumiko SHALL offer an explicit bulk "Stop processes, discard unsaved file edits, and close" action identifying the affected processes and file edits before confirmation. Confirmation SHALL stop those processes and discard those edits without deleting saved history or local unsent chat drafts. Cancellation MUST NOT apply unresolved bulk actions or imply rollback of prior explicit decisions.

#### Scenario: Confirm bulk exit
- **WHEN** a user confirms the bulk action after seeing that affected processes will stop and unsaved workspace file edits will be discarded
- **THEN** Kumiko stops those processes, discards those file edits, and closes while preserving saved histories, local unsent chat drafts, and the open layout for reopening without restoring discarded edits or live processes.

#### Scenario: Cancel bulk exit
- **WHEN** a user cancels the bulk action before its confirmation
- **THEN** the app remains open and the unresolved processes and file edits remain intact, while any earlier explicitly completed saves or stops remain completed.

### Requirement: Sidebars collapse independently without changing work
Kumiko SHALL allow the left and right sidebars to collapse completely and independently, expanding the central area without changing its splits or session state. Both sidebars SHALL remain optional to hide; terminal-first use MUST NOT require hidden sidebars or a separate application mode.

#### Scenario: Expand a terminal while keeping navigation
- **WHEN** a user collapses only the right sidebar while working in a terminal
- **THEN** the center gains that space, left navigation remains visible, and the existing split arrangement and terminal session remain intact.

#### Scenario: Restore both sidebars during running work
- **WHEN** a user hides both sidebars and later reopens them while chats or terminals are running
- **THEN** the same central splits and sessions remain active without a mode transition, restart, or retargeting.

### Requirement: First release excludes browser and mobile emulator views
Kumiko's first functional release SHALL exclude embedded browser and mobile emulator views from the workbench and launcher, including disabled or coming-soon launch choices. Neither surface SHALL be required for supported working views or terminal-native development tools.

#### Scenario: Use the release launcher for supported work
- **WHEN** a user opens the first release's tab-strip launcher
- **THEN** its supported view choices provide workbench access without requiring a browser or mobile emulator surface.

#### Scenario: Look for an excluded view type
- **WHEN** a user inspects the first release's available workbench view types
- **THEN** embedded browser and mobile emulator views are not offered as available features.
