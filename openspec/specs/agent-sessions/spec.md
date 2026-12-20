# agent-sessions Specification

## Purpose

Defines how Kumiko runs, shows, stops, closes and reopens structured coding-agent chat sessions through a runtime adapter, with honest status, immutable execution targets and conversation history kept in the runtime's own store.

## Requirements

### Requirement: An agent session starts in the selected workspace

Starting a Claude Code or Codex session SHALL require a workspace selected in the sidebar. The session SHALL run with that workspace's absolute path as its working directory, with no branch, worktree or copy created. In Scratch, the launcher SHALL ask the user to open or select a folder and SHALL start nothing. Source: direction execution-workspaces "Work begins in the selected checkout", D4; user decision 2026-10-31.

#### Scenario: Start in a checkout

- **WHEN** workspace A at `/home/u/src/app` is selected and the user chooses **Claude Code** from the + menu

- **THEN** a new tab opens holding a chat pane bound to A, and the adapter's session is created with working directory `/home/u/src/app`

#### Scenario: No workspace selected

- **WHEN** Scratch is selected and the user opens the + menu

- **THEN** **Claude Code** is marked as needing a workspace with Open folder offered, and no tab, process or session record is created

#### Scenario: Workspace unavailable

- **WHEN** the selected workspace's folder has been deleted and the user starts a Claude Code session in it

- **THEN** the start is refused with *workspace unavailable*, and no adapter process or session record is created

#### Scenario: Codex launcher

- **WHEN** workspace A is selected and the user chooses Codex from the + menu

- **THEN** a chat pane starts bound to A after a compatible profile is selected; an incompatible default opens the compatible picker and starts nothing

#### Scenario: Codex without a workspace

- **WHEN** Scratch is selected and the user chooses Codex

- **THEN** Open folder is offered and no process, tab or record is created

### Requirement: A session's execution target never changes
A session's target SHALL be its host and its workspace's absolute path and directory identity, fixed when the session is created. Sidebar selection, focusing another workspace, moving its pane or tab, and layout changes SHALL NOT change it. Moving work to another workspace SHALL need a new session. Source: ADR 0004 decision 3, D5, D28.

#### Scenario: Focus another workspace
- **WHEN** a session runs in workspace A and the user selects workspace B, then selects A again and sends the session a prompt
- **THEN** the switch itself sends the session nothing, the prompt goes to the same adapter session, whose working directory is still A's path, and the saved record still names A's path and identity

#### Scenario: Move the chat pane
- **WHEN** the user moves a running session's pane to a new tab and then into a split beside a terminal in the same workspace, and selects workspace B
- **THEN** the session keeps its process, native session id, transcript and target A, and nothing is sent to the adapter

#### Scenario: Folder replaced behind the workspace
- **WHEN** a saved session's workspace path now holds a different directory (another identity) and the user chooses Continue
- **THEN** Continue is refused with *resume unavailable: target changed*, and no adapter is started

### Requirement: Agent processes end with the session, the desktop or the host
Each session's adapter and every process it started SHALL be a contained unit, recorded before it starts, counted against the host's unit limit and refused against a workspace with *cleanup unresolved*. They SHALL be terminated when the session is closed, the desktop exits or dies, or the host exits. After an abrupt host death the next host SHALL clean them or mark the workspace *cleanup unresolved* (ADR 0001).

#### Scenario: Desktop is killed with a running session
- **WHEN** the desktop is killed while a session's agent runs a long tool command
- **THEN** no adapter, Claude Code or tool process from that session remains running

#### Scenario: Host dies abruptly
- **WHEN** the host is killed during a session's turn and the desktop starts a new host
- **THEN** the new host ends that session's process tree, or marks its workspace *cleanup unresolved* and refuses new sessions and terminals there

#### Scenario: Unit limit reached
- **WHEN** the host already runs its maximum number of units and the user starts a session
- **THEN** the start is refused with the limit stated, and no process or record is created

### Requirement: Replies and tool activity stream into the chat
A session's chat SHALL show the user's prompts, the streamed reply, thinking marked as such and its plan. Each tool call SHALL show as one tool-call line with a normalized state, a verb, a subject and folded output, as *agent-transcript-display* defines, built from what the runtime reported without inventing a location or diff. Updates SHALL change the corresponding item. Oversized content SHALL be marked truncated. Unknown update kinds SHALL be ignored.

#### Scenario: Streamed reply
- **WHEN** the user sends "explain main.dart" and the adapter streams the reply in 40 chunks
- **THEN** the reply grows in the chat as chunks arrive, in order, and the final text equals the concatenated chunks

#### Scenario: Tool call progresses
- **WHEN** the agent reports a tool call `Edit lib/a.dart` as pending, then in progress, then completed with a diff
- **THEN** one item shows verb Edit and subject `lib/a.dart`, its status mark changes from running to success, and its folded preview shows the diff of `lib/a.dart`

#### Scenario: Oversized tool output
- **WHEN** a tool call's text content is larger than the display bound
- **THEN** the item shows the content up to the bound with a *truncated* mark when open, and later updates and messages still arrive

#### Scenario: Unknown update kind
- **WHEN** the adapter sends a session update of a kind the session model does not define
- **THEN** it is not shown, the session keeps running, and later known updates are shown

### Requirement: Permission requests are answered only by an explicit choice
A supported permission request SHALL be shown in its chat with the tool call it concerns and its supported options, with their names. Claude and Codex SHALL show their offered options as before. OMP SHALL show only its supported one-shot choices. Only the user choosing an option, Stop, or closing the session SHALL answer a displayed request. Stop and close SHALL answer it as cancelled. Native withdrawal SHALL retire the card without answering. While it is pending the session status SHALL be *Waiting for approval*. Source: D37.

#### Scenario: Allow once
- **WHEN** the agent asks permission to run `npm test` with options Allow, Always allow and Reject, and the user chooses Allow
- **THEN** the adapter receives the selected option's id, the request is shown answered with Allow, and the status returns to *Running*

#### Scenario: Pane moved while a request is pending
- **WHEN** a request is pending in workspace A, and the user moves the pane to another tab, selects workspace B and then selects A again
- **THEN** A's sidebar entry shows *Waiting for approval* while B is selected, the request is still pending in the chat with its options after A is selected, and no answer has been sent

#### Scenario: Stop with a pending request
- **WHEN** the user presses Stop with a permission request pending
- **THEN** the adapter receives the request's answer as cancelled before or with the cancel, and the request is shown cancelled

#### Scenario: OMP withdraws a displayed approval
- **WHEN** OMP withdraws a pending approval or reports the end of the turn before the user answers
- **THEN** the host marks that exact request cancelled without a native reply, and a stale desktop answer cannot reach OMP or answer another request

#### Scenario: OMP permission action with no transcript credit
- **WHEN** the OMP session's event channel has no credit but its host event queue has room, and OMP raises an approval
- **THEN** the card and waiting state arrive on control. An admitted explicit reply or Stop is acknowledged there, and native turn completion is reported separately. If native input cannot admit the action, it returns busy without claiming it was sent.

### Requirement: One turn runs at a time

A session SHALL accept a prompt only while idle. While a turn runs, the prompt box SHALL keep the user's text and Send SHALL be disabled. A Claude ACP turn SHALL end when the adapter answers the prompt; a Codex turn SHALL end on its native terminal turn event, not the turn-start response, and its stop reason SHALL be shown when it is not a normal end of turn.

#### Scenario: Send while running

- **WHEN** a turn is running and the user types a second prompt

- **THEN** Send is disabled, the text stays in the box, and nothing is sent until the turn ends

#### Scenario: Turn ends with a refusal

- **WHEN** the adapter answers a prompt with stop reason `refusal`

- **THEN** the session returns to *Idle* and the chat shows that the turn ended with a refusal

#### Scenario: Prompt fails

- **WHEN** the adapter answers a prompt with an error

- **THEN** the session returns to *Idle*, the chat shows the error message, and the prompt text is shown as sent

#### Scenario: Explicit steering is separate from Send

- **WHEN** a compatible Codex turn is running

- **THEN** Send remains disabled and an explicit steering action targets that turn without starting another

### Requirement: Session status reflects runtime evidence
Each chat pane and its tab SHALL show one status as text and icon: *Starting*, *Running*, *Waiting for approval*, *Stopping*, *Idle*, *Failed*, *Ended*, *Saved, not running* or *Stopped or unknown*, as defined in the design. A status SHALL change only on evidence from the adapter, the host or the connection. Source: direction workbench-layout "Agent status is readable...", D37.

#### Scenario: Status of a background tab
- **WHEN** a session in an inactive tab raises a permission request
- **THEN** that tab shows *Waiting for approval* without becoming active

#### Scenario: Adapter exits during a turn
- **WHEN** the adapter process exits with status 1 while a turn is running
- **THEN** the status becomes *Failed* with the exit status, the turn is shown ended without a reply, the saved record remains, and Continue is offered; whether it can load or resume is decided when the user chooses it

### Requirement: Stop interrupts the turn and reports the actual result

Stop SHALL ask the runtime to cancel the current turn and known active child turns and SHALL report the outcome it observes: *Stopped*, *Finished before Stop*, *Turn ended with an error after Stop*, or *Stop not confirmed* by the design's stop deadline, replaced by the late outcome if the turn ends afterwards. Stop SHALL keep the session, its history and changed files, and SHALL NOT terminate the process. Source: ADR 0004 decision 4, D7.

#### Scenario: Stop a running turn

- **WHEN** the agent is running a long tool command and the user presses Stop, and the adapter answers the prompt with stop reason `cancelled`

- **THEN** the chat shows *Stopped*, the status is *Idle*, the adapter process is still running and accepts a new prompt

#### Scenario: Turn finished first

- **WHEN** the user presses Stop and the adapter answers the prompt with `end_turn`

- **THEN** the chat shows *Finished before Stop*, not *Stopped*

#### Scenario: Adapter ignores the cancel

- **WHEN** the user presses Stop and the adapter has not answered the prompt by the stop deadline

- **THEN** the chat shows *Stop not confirmed*, the status stays *Stopping* with the turn still running, the process is not terminated, and Close remains available

#### Scenario: Turn errors after Stop

- **WHEN** the user presses Stop and the adapter answers the prompt with an error

- **THEN** the chat shows *Turn ended with an error after Stop* with the error message, not *Stopped* or *Finished before Stop*, and the status is *Idle*

#### Scenario: Turn ends after the stop deadline

- **WHEN** *Stop not confirmed* is shown and the adapter later answers the prompt with stop reason `cancelled`

- **THEN** the chat shows *Stopped (after the deadline)* in place of *Stop not confirmed*, and the status becomes *Idle*

#### Scenario: Codex native interruption completes

- **WHEN** native Codex reports the addressed root and known active child turns interrupted

- **THEN** Stop shows Stopped, the session becomes Idle and its App Server remains live

#### Scenario: Root idle with active child

- **WHEN** a Codex root is Idle with a known running child and the user presses Stop

- **THEN** the host interrupts the child, shows Stopping until a native outcome, and does not kill the process

#### Scenario: One child interruption is unsupported

- **WHEN** an addressed child's interruption cannot be confirmed by the deadline

- **THEN** Stop shows Stop not confirmed with the child reason, stays Stopping and leaves Close available

### Requirement: Closing a running agent asks for confirmation

Closing a pane or tab with a running agent turn or known child work SHALL ask "Are you sure you want to stop the running agent?" in one confirmation with any busy terminals. The dialog SHALL warn when OMP may still be working. Cancel SHALL keep work running. Confirm SHALL cancel addressable work, answer pending requests as cancelled and settle the process tree. Other sessions SHALL close without prompting. Moving SHALL NOT warn. Source: direction "Agent tab close depends on running work", D7.

#### Scenario: Close an idle session

- **WHEN** the user closes the pane of an idle session with no known active child work and no OMP activity uncertainty
- **THEN** no confirmation is shown, the adapter's process tree is settled, the pane closes, and the session's saved record remains

#### Scenario: Cancel closing a running session

- **WHEN** the user closes the pane of a running session and chooses Cancel
- **THEN** the pane, its place in the split, and the turn keep running, and no cancel was sent to the adapter

#### Scenario: Confirm closing a running session

- **WHEN** the user closes a running session's pane and confirms
- **THEN** the turn is cancelled or stopped by containment, the process tree is settled or reported unresolved, the saved record remains, and files the agent changed are left as they are

#### Scenario: Tab with a running agent and a live terminal

- **WHEN** the user closes a tab holding a running session and a terminal running a program
- **THEN** one confirmation names both, and confirming ends both and closes the tab

#### Scenario: Turn ends while the confirmation is open

- **WHEN** the confirmation is open and the turn and any known child work end on their own, with no OMP activity uncertainty, and the user then confirms
- **THEN** the session is closed as an idle session, with no cancel sent

#### Scenario: Close idle root with running child

- **WHEN** the user closes an Idle Codex or OMP root whose known child is running
- **THEN** the shared close confirmation names delegated work, Cancel preserves it and Confirm settles the root unit and all descendants or reports unresolved cleanup

#### Scenario: Close with uncertain OMP work

- **WHEN** the user closes an OMP root that is not known to be quiescent and its delegated activity is incomplete or unavailable
- **THEN** the confirmation says OMP may still be working, and sends no close or cancel until the user confirms

### Requirement: Each session keeps a saved record; transcripts stay in the runtime
The host SHALL store one record per session with its Kumiko session id, runtime kind, adapter name and version, native session id, role `coding` and target, written when the adapter returns the native session id. Prompts, replies and tool output SHALL NOT be written to Kumiko's store or logs; the conversation SHALL remain in the runtime's own history. The one exception is a session's unsent draft, stored until it is sent or cleared. Source: ADR 0004 decision 3, D29, D46.

#### Scenario: Record survives restart
- **WHEN** a session is started in workspace A and the host is restarted
- **THEN** the store holds its record with the same Kumiko id, native session id, adapter version and A's path and identity

#### Scenario: Start fails before a native id
- **WHEN** the adapter fails `session/new`
- **THEN** no session record is stored, and the pane shows the failure with Retry

#### Scenario: No transcript in Kumiko's files
- **WHEN** a session exchanges a prompt containing the text `kumiko-canary-7f3a` and the host is stopped
- **THEN** that text appears in no file under Kumiko's profile directory, including the store and host logs

#### Scenario: An unsent draft is the only stored text
- **WHEN** the user leaves `kumiko-canary-5b2e` unsent in a session's composer and quits
- **THEN** that text appears in the store only as that session's draft, and in no log or other file under the profile directory

### Requirement: Reopen shows saved sessions and continues only on request

After quit and reopen, a chat pane SHALL show its session as *Saved, not running*. Only explicit **Continue** SHALL open the saved native session at its immutable target. Verified recovery SHALL show native history when available, else say "earlier messages not shown" with a reason when known. Claude retains load before resume. Codex and OMP use their native identity and history paths. No runtime SHALL receive a resubmitted prompt or rerun a tool from history. Source: ADR 0004 decision 5, D7.

#### Scenario: Continue through load

- **WHEN** the user chooses Continue on a saved session and the adapter started for it reports a version qualified for load
- **THEN** the earlier prompts, replies and tool cards appear in the chat, the status becomes *Idle*, no prompt is sent to the adapter, and the next prompt continues that conversation

#### Scenario: Continue through resume

- **WHEN** the user chooses Continue, and the adapter started for it has resume claimed but not load
- **THEN** the chat shows "earlier messages not shown", the status becomes *Idle*, and the next prompt continues the same native session

#### Scenario: Reopen starts nothing

- **WHEN** the app reopens with three saved chat panes
- **THEN** each shows *Saved, not running*, and the host's ledger holds no agent unit until the user chooses Continue

#### Scenario: Codex restores through native history

- **WHEN** the user continues a compatible Codex saved thread
- **THEN** native thread resume and bounded history reads restore that thread without sending a turn-start request

#### Scenario: OMP continuation is unavailable for this record

- **WHEN** a saved OMP record has no exact native locator or the connected host cannot continue OMP records
- **THEN** the pane shows Continue unavailable with the reason, keeps the saved record and the draft and offers no automatic replacement

### Requirement: Unavailable resume is visible
When Continue cannot use load or resume, the pane SHALL show *resume unavailable* with the reason and keep the saved record. Reasons include: an unqualified version, a capability not advertised, history missing, the target missing or changed, the workspace with *cleanup unresolved*, and the record unknown to the host. Kumiko SHALL NOT start a substitute conversation.

#### Scenario: History deleted
- **WHEN** the runtime's history for a saved session was deleted and the user chooses Continue
- **THEN** the pane shows *resume unavailable* with the adapter's error, the adapter process is terminated, and no new conversation is created

#### Scenario: Cleanup unresolved
- **WHEN** the saved session's workspace has *cleanup unresolved* and the user chooses Continue
- **THEN** the pane shows *resume unavailable: cleanup unresolved*, and no process is started

#### Scenario: Start a fresh session instead
- **WHEN** a pane shows *resume unavailable* and the user chooses New session
- **THEN** a new session with a new Kumiko id starts in the same workspace, and the old record is kept unchanged

### Requirement: Host loss marks sessions stopped or unknown
When the host is lost, every open chat pane SHALL show *Stopped or unknown*, never *Running* or *Idle*. Pending permission requests SHALL be shown unanswerable. After the host restarts, the panes SHALL show *Saved, not running*, with Continue for sessions whose record names the pane's workspace and can otherwise be continued.

#### Scenario: Host killed mid-turn
- **WHEN** the host is killed while a session runs a turn
- **THEN** the pane shows *Stopped or unknown* within the host-loss detection bound, and Send, Stop and the request options are disabled

#### Scenario: Restart host
- **WHEN** the user restarts the host after the loss, and the session's record names the pane's workspace and can otherwise be continued
- **THEN** the pane shows *Saved, not running* with Continue, and no adapter is running for it

### Requirement: Native authentication is reported, never managed

Kumiko SHALL use the selected runtime's existing sign-in and SHALL NOT sign in, store credentials, or pass credentials of its own to the adapter. When the adapter reports that authentication is required, the pane SHALL name that runtime and explain how to sign in natively, and offer Retry. Source: direction agent-tool-access "AI provider accounts remain native", D14, D20.

#### Scenario: Not signed in

- **WHEN** the adapter answers `session/new` with an authentication-required error

- **THEN** the pane shows that Claude Code is not signed in, suggests running `claude` in a terminal and signing in, offers Retry, and no session record is created

#### Scenario: Sign-in expires mid-session

- **WHEN** a prompt fails with an authentication-required error in a running session

- **THEN** the session returns to *Idle*, the chat shows the sign-in message, and the session record is unchanged

#### Scenario: Codex authentication is required

- **WHEN** a Codex start or turn returns an authentication signature confirmed by exact-version real evidence

- **THEN** the pane names Codex, suggests native Codex sign-in and offers explicit Retry while preserving the saved identity when present

#### Scenario: Unrecognized Codex auth-like error

- **WHEN** a Codex error resembles an authentication failure but has no confirmed classifier signature

- **THEN** the pane shows its bounded native error without claiming auth-required or managing credentials

### Requirement: Session event volume is bounded without silent loss
Transcript events SHALL reach the desktop in order through a bounded path. When the desktop does not keep up, the host SHALL stop reading that adapter's output, not drop events. A single adapter message over the design's size bound SHALL end the session as *Failed* with the reason. The desktop SHALL keep each chat's transcript within the design's display bound, hiding the oldest entries with a visible marker.

#### Scenario: Slow consumer
- **WHEN** the desktop stops consuming a session's events while the adapter streams a long reply
- **THEN** the host stops reading that adapter's output at the bound, and once consumption resumes every event arrives in order with none missing

#### Scenario: Oversized adapter message
- **WHEN** the adapter writes one line larger than the message size bound
- **THEN** the session shows *Failed: adapter message too large*, its process tree is terminated, and the saved record remains

#### Scenario: Long conversation
- **WHEN** a chat's transcript grows past the display bound
- **THEN** the oldest entries are hidden behind a marker saying earlier messages are hidden, and the session keeps running

### Requirement: Unsent drafts are stored per session
The composer text of a session with a saved record SHALL be stored by the host under that session only: while typing within the draft save bound, when its pane closes and when the app quits. A draft SHALL NOT be sent automatically, logged, or moved to another session. Text in a pane with no saved record SHALL stay in memory only, marked *Draft not saved*. Source: direction "Unsent conversation drafts remain local and scoped", D7.

#### Scenario: Draft survives quit
- **WHEN** the user types "check the tests" into session A's composer without sending and quits Kumiko
- **THEN** the store holds that text as A's draft, and no prompt was sent to A's adapter

#### Scenario: Draft survives a desktop kill
- **WHEN** the user types into session A's composer, waits longer than the draft save bound, and the desktop is killed
- **THEN** the store holds the typed text as A's draft

#### Scenario: Draft survives closing the pane
- **WHEN** the user types into idle session A's composer and closes its pane
- **THEN** the pane closes without a prompt and the store still holds A's draft

#### Scenario: No saved record yet
- **WHEN** the user types into a pane whose session start failed before a native id
- **THEN** the pane shows *Draft not saved*, and no draft is stored

#### Scenario: Draft too large
- **WHEN** the composer text exceeds the per-draft bound
- **THEN** the pane shows *Draft not saved: too long*, the previously stored draft stays as it was, and the composer keeps the text

#### Scenario: Draft storage full
- **WHEN** saving a new draft would exceed the total draft bound
- **THEN** the save is refused, the pane shows *Draft not saved: draft storage full*, and every other stored draft is unchanged

#### Scenario: Save fails
- **WHEN** a draft save fails because the host is lost
- **THEN** the pane shows *Draft not saved*, the composer keeps the text, and the next edit after the host restarts saves it again

### Requirement: Closing with an unsaved draft says it will be lost
Closing a chat pane or tab, or quitting, while a draft's latest text is not stored (its save was refused or failed, or a flush did not complete) SHALL name that pane in the close confirmation or exit dialog as *Draft not saved* with the reason, stating the text will be lost. Cancel SHALL keep the pane and its text. A draft whose latest text is stored SHALL NOT cause a prompt. Source: D7.

#### Scenario: Close a pane with a refused draft
- **WHEN** session A's latest draft save was refused `draft-cap` and the user closes A's pane
- **THEN** the confirmation names A as *Draft not saved: draft storage full*, Cancel keeps the pane and the composer text, and confirming closes it

#### Scenario: Close a pane with a stored draft
- **WHEN** session A's latest draft text is stored and A is idle, and the user closes its pane
- **THEN** no confirmation is shown and A's draft stays stored

### Requirement: A restored pane shows its session's draft
When a chat pane is restored on reopen, its composer SHALL show the stored draft of its own session, before and after Continue. *New session* in that pane SHALL start with an empty composer and leave the old session's draft stored with it. If the old composer's text cannot be stored when the user chooses *New session*, the pane SHALL name the reason and ask before the text is lost. Source: direction "Unsent conversation drafts remain local and scoped", D7.

#### Scenario: Draft returns on reopen
- **WHEN** the user quits with an unsent draft in session A and reopens Kumiko
- **THEN** A's pane shows *Saved, not running* with the draft in its composer, and nothing is sent until the user chooses Continue and then Send

#### Scenario: New session after resume unavailable
- **WHEN** a restored pane of session A shows *resume unavailable* with a draft, and the user chooses New session
- **THEN** the new session's composer is empty, and A's draft stays stored for A

#### Scenario: New session with a draft that cannot be stored
- **WHEN** the composer of ended session A holds text whose save fails, is refused or does not finish within 2 s, and the user chooses New session
- **THEN** a confirmation names the reason and says the text will be lost; Cancel keeps A's pane and its text and starts nothing, and confirming starts the new session with an empty composer

#### Scenario: Stored draft cannot be read
- **WHEN** a restored pane asks for its draft and the host refuses or fails the read
- **THEN** the composer is empty, the pane shows *Draft not loaded* with the reason, and the stored draft is not overwritten until the user types

#### Scenario: Typing after a failed load
- **WHEN** session A's stored draft has revision 500, its load fails, and the user types new text Q and waits for it to be saved
- **THEN** Q is stored as A's draft, and after a reopen A's composer shows Q

#### Scenario: Send right after a failed load
- **WHEN** session A's stored draft P has revision 500, its load fails, the user types Q and sends it at once, the host acknowledges the prompt, and the desktop is then killed
- **THEN** after a reopen A's composer shows neither P nor Q, and neither text appears in any file under the profile directory

#### Scenario: Send before a slow load returns
- **WHEN** a restored pane of session A is slow to load its stored draft P, the user types Q and sends it before the load returns, the host acknowledges the prompt, and the desktop is then killed
- **THEN** after a reopen A's composer shows neither P nor Q

#### Scenario: Load arrives after the user typed
- **WHEN** a restored pane of session A is slow to load its stored draft P, and the user types Q before the load returns
- **THEN** the composer keeps Q, and after the save Q is stored as A's draft

### Requirement: A sent or cleared draft cannot be recovered
Before dispatching a composer send to the adapter, the host SHALL remove the stored draft if it is the sent text or an earlier edit of it; newer or unrelated text stays. An empty composer removes the draft. Once a removal is committed, its text SHALL be unrecoverable from every file under the profile directory. A failed removal SHALL refuse the send before dispatch. Source: D7, D29.

#### Scenario: Send removes the draft
- **WHEN** the user types a prompt containing `kumiko-canary-d1f9` into session A's composer, waits for the draft to be saved, sends it, and the host acknowledges the prompt
- **THEN** while the host is still running, that text appears in no file under Kumiko's profile directory, including the stores, their journals and the host logs

#### Scenario: Clearing removes the draft
- **WHEN** the user empties session A's composer after its draft was saved and quits
- **THEN** A has no stored draft and its earlier text appears in no file under the profile directory

#### Scenario: Retry with a different draft
- **WHEN** session A's prompt P failed, the user types and saves draft Q, and then chooses Retry, which resends P and is accepted
- **THEN** Q stays stored as A's draft and stays in the composer

#### Scenario: Stale save while a prompt is being sent
- **WHEN** session A's composer holds P with its save still pending, the user sends P, the host removes the draft, the pending save of P is refused as stale before the desktop receives the acknowledgement, the prompt is accepted, and the desktop is then killed
- **THEN** after the acknowledgement P's text appears in no file under the profile directory, and after a reopen A's composer does not show P

#### Scenario: Edits while a prompt is being sent
- **WHEN** the user sends prompt P from A's composer and types new text R before the host acknowledges P
- **THEN** after the acknowledgement R is stored as A's draft, and P's text appears in no file under the profile directory

#### Scenario: Prompt refused by the adapter
- **WHEN** the user sends A's draft, the host removes it, and the adapter then refuses the prompt
- **THEN** the composer still holds the text, it is stored again as A's draft, and the pane shows the refusal

#### Scenario: Removal fails
- **WHEN** the user sends A's draft and the host cannot commit the draft removal because of a store error
- **THEN** the prompt is refused with that error before it reaches the adapter, nothing runs, the draft stays stored and in the composer, and sending again later is safe

#### Scenario: Removal commits after its deadline
- **WHEN** the draft removal for A's send commits only after the draft deadline, the prompt was refused, the desktop's first attempt to store the composer text again was refused because the store was not responding, and the user types nothing more
- **THEN** once the store answers again A's composer text is stored as A's draft, and the prompt never ran

#### Scenario: Send while draft storage is unavailable
- **WHEN** session A has stored draft P, the draft store fails to open at the next launch, the user continues A, types Q and sends it
- **THEN** the prompt is refused *draft storage unavailable* before it reaches the adapter, nothing runs, the composer keeps Q, and after a launch with working storage A's draft is P and nothing was sent

#### Scenario: Reset draft storage
- **WHEN** drafts are unavailable because the draft store cannot be opened, and the user chooses **Reset draft storage** and confirms that stored drafts will be lost
- **THEN** every stored draft is gone, composer sends work again, and each open composer's text is stored as its session's draft

#### Scenario: Draft storage not responding at send
- **WHEN** the draft store is held inside a commit and the user sends A's draft
- **THEN** within the draft deadline the prompt is refused *draft storage not responding* before it reaches the adapter, nothing runs, and once the store answers again the composer text is stored as A's draft without the user typing

### Requirement: Agent composers support keyboard editing and submission

Claude Code, Codex, and OMP SHALL share composer shortcuts: unmodified Enter follows Send, Shift+Enter inserts a line break without sending, and Up recalls the last accepted prompt only into an empty composer. Enter that confirms an IME candidate SHALL NOT send. Recall SHALL edit the draft without sending or reading saved history. With text present, Up SHALL retain normal caret behavior. Source: M2-F1, issue #11, direction D7 and D29.

#### Scenario: Submit a nonblank draft with Enter
- **WHEN** the focused composer contains a nonblank draft, Send is available, and the user presses Enter outside IME composition
- **THEN** it submits the draft once through the Send path without adding a line break

#### Scenario: Enter on a blank draft or during a reply
- **WHEN** the user presses Enter and the draft is empty or whitespace-only, or a reply is streaming and Send is disabled
- **THEN** the draft remains unchanged and Kumiko does not send, queue, or steer a prompt

#### Scenario: Confirm an IME candidate
- **WHEN** Enter confirms an active IME composition in the composer
- **THEN** the IME can finish the composition without Kumiko sending the draft or inserting a line break

#### Scenario: Insert a line break with Shift+Enter
- **WHEN** the user presses Shift+Enter at a caret or over selected text outside IME composition
- **THEN** a line break replaces the selection, the caret follows it, and no prompt is sent

#### Scenario: Recall the last accepted prompt
- **WHEN** the user presses unmodified Up with an empty composer after sending prompts in this open conversation
- **THEN** the composer contains the most recent accepted prompt with the caret at its end, without sending it

#### Scenario: Recall skips a refused prompt
- **WHEN** prompt A was accepted in this conversation, a later prompt B was refused before dispatch, and the user empties the composer and presses Up
- **THEN** the composer contains A with the caret at its end, and nothing is sent

#### Scenario: Recall does not cross conversations or restore history
- **WHEN** the composer is empty and no prompt has been accepted in this open conversation, including after a pane is closed and reopened or Kumiko restarts with restored history
- **THEN** Up leaves the composer empty and sends nothing

#### Scenario: Navigate a nonempty composer
- **WHEN** the user presses Up from a lower line in a multiline draft
- **THEN** the caret moves to the previous line without replacing any draft text

### Requirement: A subagent pane views its parent's child without owning work

An OMP child view SHALL open from the parent's child activity as a workbench pane with the parent's workspace binding. It SHALL NOT own a process, draft, approval or Continue. Closing or moving the view SHALL NOT affect parent or child execution. Source: ADR 0011, direction D7 and S2.

#### Scenario: Open and close a child pane

- **WHEN** the user selects a child from its parent chat, moves its pane and then closes that pane while the child is running
- **THEN** it opens beside the parent as a split in the parent tab, renders only that child's chat, retains the original workspace through the move, and closes without a stop warning or a command sent to the runtime

#### Scenario: Parent ends while a child pane is open

- **WHEN** the parent is closed or the app reopens with a saved child-pane location
- **THEN** the child pane shows that its run ended or is unavailable, keeps any already displayed content in that app instance, and never starts a runtime or subscribes to a different child

#### Scenario: Split reaches its pane limit

- **WHEN** the parent tab cannot accept another split under the layout limits
- **THEN** the workbench reports the limit and leaves the parent and its components running in the unchanged layout

### Requirement: Text updates are local to the streaming chat

A text delta SHALL update only its owning visible chat pane. It SHALL NOT rebuild the sidebar, tab strip, another pane, or hidden chat. Desktop ingestion, record counting and credit SHALL NOT depend on pane visibility, mounting or frame callbacks. A hidden or minimized chat SHALL drain its channel like a visible one and show its current retained transcript when shown again. Actual status changes SHALL still update existing status displays. Source: D60.

#### Scenario: Three sessions stream at once

- **WHEN** three sessions are open and interleaved text deltas reach two visible chats and a hidden chat, with no change of status or layout
- **THEN** each visible chat's text batch rebuilds only its own pane, with no rebuild of the sidebar, tab strip, sibling pane on behalf of another session, or hidden chat

#### Scenario: Return to a chat that streamed while hidden

- **WHEN** the user shows a chat after text and ordered transcript events arrived while it was hidden
- **THEN** the pane shows its latest retained transcript in order, without replaying intermediate frames or starting another session

#### Scenario: Runtime status changes during streaming

- **WHEN** a streaming session reports Waiting for approval or Idle between text batches
- **THEN** the workbench receives the status change and the tab shows the new status, while the text batches alone rebuild neither the tab strip nor the sidebar

### Requirement: Desktop chat batches text in transcript order

The desktop SHALL apply successive compatible text deltas in batches. A tool, permission or turn boundary SHALL flush prior text into its transcript position before applying that boundary. A permission request SHALL remain actionable on control before its ordered transcript position arrives. A terminal control notification SHALL NOT finalize a message ahead of trailing transcript text. Source: D60 and ADR 0012 decision 2.

#### Scenario: Mixed events in one display cycle

- **WHEN** a chat receives a burst of text, a tool event, more text, a permission boundary, more text and a turn boundary before the next display update
- **THEN** each contiguous run of compatible text is applied as a batch and the chat retains every fragment in order around those boundaries; the last admitted batch is applied before the desktop releases a drained channel

#### Scenario: Control overtakes trailing data

- **WHEN** both peers support ordered permission positions and a permission request or turn-end control message arrives before earlier transcript data
- **THEN** the permission is actionable immediately, earlier text appears before the ordered permission position, and trailing turn text is displayed before the ordered turn boundary

### Requirement: Agent replies render as Markdown blocks

Agent replies SHALL render as Markdown blocks. Appending text SHALL NOT rebuild a settled block. Later text that changes an unsettled block SHALL update it before the turn ends. A completed message SHALL match rendering its retained text in one pass. Rendering SHALL NOT execute HTML, load remote or local resources, or make a link perform an action; raw HTML and images render as inert text. Source: D60.

#### Scenario: A completed message matches a full render

- **WHEN** a reply containing paragraphs, headings, lists, and fenced code completes after several text batches
- **THEN** the completed message matches the full render of the same text and each settled block has retained its rendering across subsequent text batches

#### Scenario: A paragraph changes when a later link definition arrives

- **WHEN** a paragraph contains a reference link whose definition arrives in a later batch, while the turn is still running
- **THEN** the paragraph renders the resolved link before the turn ends, without rerendering unchanged settled blocks

#### Scenario: A later line changes the preceding block

- **WHEN** a text batch ends with a paragraph-like line and the next batch turns it into a setext heading, or finishes a partial fence or list
- **THEN** the changed block matches the full render of the current text and settled blocks are not rebuilt

#### Scenario: Permission separates two assistant replies

- **WHEN** assistant text is followed by a permission row and then more text from the same assistant identity
- **THEN** the permission row closes the earlier display reply and later text renders separately; a link definition after the row cannot change the earlier reply, whether placement is ordered or based on arrival with an older peer

#### Scenario: Reply markup cannot cause actions

- **WHEN** a reply contains an HTML block, inline HTML, an image with a remote URL and links targeting `javascript:` and `file:` URLs
- **THEN** HTML and image alt text appear as inert text, links cannot be activated, and rendering makes no network or file request

### Requirement: The chat follows latest output until the user scrolls away

A chat at the latest output SHALL follow new output. Scrolling away SHALL preserve the reading position and show **Jump to latest** with the number of new lines when nonzero. Activating the control SHALL return to the newest output, return focus to the transcript, clear the count and resume following. Source: D60 and the approved November mockup.

#### Scenario: Follow the stream and jump back to it

- **WHEN** output arrives at the bottom, the user scrolls up, more lines arrive, and the user activates **Jump to latest**
- **THEN** the view follows only until the user scrolls up, then preserves the reading position and shows the new-line count, and on activation returns to the bottom, clears the count and follows later output

#### Scenario: Return to the bottom without using Jump to latest

- **WHEN** the reader has scrolled away and scrolls back to the bottom manually
- **THEN** the control and count clear, and later output is followed again

### Requirement: A saved chat opens only in its own workspace
When a restored chat pane names a saved session that Kumiko cannot confirm started in the pane's workspace, the pane and the record SHALL be kept, and the pane SHALL show the session's saved folder and the reason. Its draft SHALL NOT be shown or changed there, and **Continue** SHALL NOT be offered. Closing such a pane SHALL NOT end or change what the session's own pane shows, its delegated-work views included. This SHALL hold on every restore. Kumiko SHALL NOT rebind the pane or the session.

#### Scenario: Pane and session name the same workspace
- **WHEN** Kumiko reopens with a chat pane bound to A whose saved session started in A and can otherwise be continued
- **THEN** the pane shows the session's draft and offers **Continue** as before

#### Scenario: Session of another workspace after the upgrade
- **WHEN** the previous layout holds a chat pane bound to A whose saved session started in B, and the user starts this build and reopens it once more
- **THEN** both times the pane is in A's surface and names B, no draft is shown, **Continue** is not offered, B's draft is unchanged, and other chats in A can be continued

#### Scenario: Session with no recorded workspace
- **WHEN** a chat pane bound to A names a saved session whose record holds a folder path but no workspace, before the upgrade and after a later reopen
- **THEN** both times the pane stays in A's surface with the saved path and the reason, no draft is shown, and **Continue** is not offered

#### Scenario: Mismatched pane beside the real chat
- **WHEN** a chat pane bound to A and one bound to B both name the same saved session, which started in B, in either pane order
- **THEN** B's pane has the composer with the session's draft and, when the session can otherwise be continued, offers **Continue**; A's has neither, and closing A's pane changes nothing in B's

#### Scenario: Mismatched pane closed beside a live child view
- **WHEN** an OMP session started in B is named by a pane in A and one in B, the user continues it in B, it opens a live child view, and the user closes A's pane
- **THEN** the child view stays open and keeps showing the child's updates

#### Scenario: Mismatched chat after a host restart
- **WHEN** a chat pane bound to A names a saved session that started in B, and the host is lost and restarted
- **THEN** the pane still names B, with no composer, no draft and no **Continue**

#### Scenario: Many saved chats in a folder with a long path
- **WHEN** Kumiko reopens with 96 chat panes bound to A, each naming its own saved session of A, A's path holds characters that grow when encoded, and one more pane bound to C names a session of A
- **THEN** every pane in A shows its draft, and offers **Continue** when its session can otherwise be continued, and the pane in C offers neither

### Requirement: A chat shows the settings it started with

When ready, a chat SHALL show one settings line per run, from that run's settings event. It SHALL identify Permissions, model and effort as confirmed, passed on the command line or agent-owned. For negotiated Codex it SHALL show verified Permissions, the reported model and effort labelled requested or Codex default, omitting effort if neither is known. When Kumiko's settings were not applied, it SHALL say so and give the reason instead of showing values.

#### Scenario: Claude Code confirmed

- **WHEN** a Claude Code session starts and the adapter confirms Accept edits, `opus` and `high`
- **THEN** the chat shows *Started with Accept edits · model opus · effort high, confirmed by Claude Code*

#### Scenario: OMP with a stricter level

- **WHEN** an OMP session starts at Approve for me with no model or effort set
- **THEN** the chat shows that it started with Accept edits in place of Approve for me, on OMP's command line, with OMP's own model and effort

#### Scenario: Start anyway

- **WHEN** a Claude Code session started with **Start anyway** on adapter 0.80.0 becomes ready
- **THEN** the chat says it started on the adapter's own settings and that Kumiko's level, model and effort are not applied, naming 0.80.0

#### Scenario: Codex chat

- **WHEN** a Codex session becomes ready while Kumiko does not apply Codex settings
- **THEN** the chat says that Codex's own config decides its permissions, model and effort, and shows no Kumiko level

#### Scenario: Negotiated Codex chat

- **WHEN** a negotiated Codex run becomes ready with verified settings
- **THEN** its line reports the verified level and reported model, says network is off for workspace-write, and labels effort as requested or Codex default rather than as passed on the command line

#### Scenario: Continue shows the settings of this run

- **WHEN** a saved Claude Code chat is continued after its profile's level changed from Ask to Full access
- **THEN** the chat shows a line with Full access for this run

### Requirement: A running chat keeps the settings it started with

Editing a profile or the all-agents level SHALL NOT send updated settings to a running session or change its chat line. The next start or Continue SHALL capture and apply the settings at that moment.

#### Scenario: Level changed while a chat runs

- **WHEN** a Claude Code chat runs at Full access and the user sets the all-agents level to Ask
- **THEN** that chat still runs at Full access, its line is unchanged, and a new Claude Code chat starts at Ask

#### Scenario: Profile removed while a chat runs

- **WHEN** the user removes the profile a running chat started with
- **THEN** the chat keeps running with its settings and its line is unchanged

### Requirement: A chat accepts prompts only after showing its settings

A chat SHALL accept a prompt only after both host readiness and the desktop processing that run's settings event (C16). This applies to every runtime, new start, Continue and **Start anyway**. Until then the composer SHALL be disabled and say it is waiting for the session's settings. If the event channel fails before the settings arrive, the chat SHALL never accept a prompt for that run and SHALL show the stream failure with Close.

#### Scenario: Ready arrives before the settings

- **WHEN** the desktop receives the ready state for a new Claude Code session before that run's settings event
- **THEN** the composer stays disabled until the settings line is shown, then accepts a prompt

#### Scenario: Continue replay fills the channel

- **WHEN** Continue's replay uses all the event channel's credit and the ready state arrives first
- **THEN** the composer stays disabled until the replay and the settings line have been shown

#### Scenario: OMP and Codex sessions

- **WHEN** a new OMP or Codex session is ready on the host before the desktop attaches
- **THEN** the chat accepts a prompt only after showing that run's settings line

#### Scenario: Start anyway warning comes late

- **WHEN** a Claude Code session started with **Start anyway** is ready and its settings event is delayed
- **THEN** the composer stays disabled until the not-applied warning is shown

#### Scenario: Event channel fails first

- **WHEN** the run's event channel ends before its settings event arrives and before all the run's events were delivered
- **THEN** the chat never accepts a prompt for that run, shows the stream failure, and offers Close

#### Scenario: Settings failure is not a stream failure

- **WHEN** a Claude Code run fails while applying its settings and its event channel has not ended early
- **THEN** the chat shows the settings failure naming the field, not a stream failure, whether the exit or the run's last event arrives first, and also when the run had no events

### Requirement: The host maps Claude tool calls to shared terms
For a peer that negotiated `agent-transcript-v1`, the host SHALL map ACP kinds `read`, `edit`, `delete`, `move`, `search`, `execute` and `fetch` to categories read, edit, edit, edit, search, run and fetch, and statuses `pending`, `in_progress`, `completed` and `failed` to states running, running, succeeded and failed. The subject SHALL be the first location's path. Input SHALL come from the call's raw input when the adapter sends one, converted as *Tool input becomes named entries* defines.

#### Scenario: Edit with one location
- **WHEN** the Claude adapter reports a new tool call of kind `edit` with location `lib/a.dart` and status `pending`
- **THEN** the event carries category edit, subject `lib/a.dart` and state running

#### Scenario: Several locations
- **WHEN** a Claude `read` reports locations `lib/a.dart`, `lib/b.dart` and `lib/c.dart`
- **THEN** the subject is `lib/a.dart` and the event's locations keep all three, so the line can show two more files

#### Scenario: New call without kind or input
- **WHEN** a new Claude tool call has no `kind`, no locations and no raw input
- **THEN** the event carries category other, the title as verb, no subject and no input

### Requirement: The host maps Codex items to shared terms
For a peer that negotiated `agent-transcript-v1`, the host SHALL map Codex `commandExecution` to run (subject the command), `fileChange` to write when every change adds a file and to edit otherwise (subject the first path), `mcpToolCall` to mcp (verb `server.tool`) and `dynamicToolCall` to other (verb its tool name), with input from the item's `arguments` when present, a command's input from its `command` and `cwd`, and output from its `inputText` content items as bounded text. Other Codex item types SHALL not become tool lines.

#### Scenario: Command started
- **WHEN** Codex sends `item/started` for a command execution and sends no output or completion yet
- **THEN** the chat shows a running Run line for that command until `item/completed` arrives

#### Scenario: Command too wide for the pane
- **WHEN** Codex starts a command in working folder `/repo` whose text is wider than the header but fits within 1 KiB of encoded JSON string contents and contains no run secret
- **THEN** the event's input holds `command` with the whole command and `cwd` `/repo`, and the folded header cuts the command off while the open item's header shows all of it

#### Scenario: Mixed file change
- **WHEN** a Codex `fileChange` adds `lib/new.dart` and updates `lib/old.dart`
- **THEN** the event carries category edit and subject `lib/new.dart`, and its content keeps both diffs

#### Scenario: Dynamic tool call completes
- **WHEN** both peers negotiated `agent-transcript-v1` and Codex starts a `dynamicToolCall` `lookup` and later completes it with one `inputText` content item
- **THEN** one card shows verb `lookup`, first running, then succeeded with that text as its output

#### Scenario: Dynamic tool call fails
- **WHEN** a negotiated Codex `dynamicToolCall` completes with status `failed`, `success` false and one `inputText` item holding an error
- **THEN** the card shows failed with the error text as its output

#### Scenario: Dynamic tool call in history
- **WHEN** the desktop loads Codex history with a `dynamicToolCall` first seen `completed` with an `inputImage` item only
- **THEN** the card shows succeeded with no output and a note that image output is not shown, and was never shown running

#### Scenario: Item that is not a call
- **WHEN** Codex sends `item/started` for a `webSearch`, `sleep` or unknown item type
- **THEN** no tool line appears for it

### Requirement: Codex statuses map to shared states
For a peer that negotiated `agent-transcript-v1`, the host SHALL map Codex statuses `inProgress`, `completed`, `failed` and `declined` to running, succeeded, failed and declined, carry a command's `exitCode` when reported, and mark a command with a non-zero exit code failed.

#### Scenario: Failing command
- **WHEN** Codex completes a `commandExecution` for `dart test` with status `completed` and exit code 1
- **THEN** the event carries category run, subject `dart test`, state failed and exit code 1

#### Scenario: Unknown native status
- **WHEN** a Codex item that showed running reports a status the host does not map
- **THEN** the event carries no state and the item keeps its running mark

### Requirement: Tool input becomes named entries
The host SHALL convert native input with bounded work: an object becomes one entry per top-level key in native order, any other value one entry named `input`. Strings are sent as text, other values as a bounded prefix of their JSON text. At most 256 top-level entries SHALL be inspected, no dropped value built, and the rest marked clipped. Entries that existed but were all dropped give an empty `input` with `inputClipped`. A subject SHALL come from the native argument, not the bounded input.

#### Scenario: Non-object input
- **WHEN** a Claude tool's raw input is the list `["a", "b"]`
- **THEN** the input has one entry named `input` whose value is `["a","b"]`

#### Scenario: Subject past the input bound
- **WHEN** an OMP `read` has nine 1 KiB arguments before its `path` argument
- **THEN** the subject is that path, and the input is cut with `inputClipped` set

#### Scenario: Many rejected names before a valid one
- **WHEN** an OMP `read` has 300 arguments with names over 64 bytes, then `path`
- **THEN** the conversion inspects 256 entries, the input is empty with `inputClipped` set, and the subject is still that path

#### Scenario: Every entry dropped
- **WHEN** every input entry has a name longer than 64 bytes
- **THEN** the event carries an empty input with `inputClipped` set, and the open item shows that input was clipped

### Requirement: The event names the input entry its subject came from
When the subject came from a named native argument, the host SHALL name that argument in `subjectInput`, on the same event as the `input` it refers to: the OMP table's argument, and `command` for a Codex command. Claude Code subjects come from locations or the title, not from a named argument, so Claude events and every other event SHALL carry no `subjectInput`.

#### Scenario: Subject entry named
- **WHEN** an OMP `write` has arguments `path` `a.txt` and `content` `a.txt`
- **THEN** the event carries subject `a.txt` and `subjectInput` `path`

#### Scenario: Claude input equal to the subject
- **WHEN** a Claude edit has location `lib/a.dart` and raw input `file_path` `lib/a.dart` and `old_string` `lib/a.dart`
- **THEN** the event carries no `subjectInput`, and the open item shows both entries

#### Scenario: Input replaced without a subject entry
- **WHEN** a call's first event carries `subjectInput` `path` and a later update carries `input` without `subjectInput`
- **THEN** the desktop drops the earlier `subjectInput` with the earlier input and leaves out no entry

### Requirement: A tool's first event may be terminal
The host SHALL map a first event's reported status like any other, so a call first seen completed, failed, declined or incomplete, as in history, shows that state with no running step. A first admitted event with an unknown status, or without a status where the runtime allows none, SHALL carry no state and show a neutral mark; a completion envelope SHALL never mean success by itself. Native events the adapter rejects today, such as a Codex command without a status, SHALL stay rejected.

#### Scenario: Historical completion
- **WHEN** the desktop loads Codex history with a command item whose status is `completed` and exit code 0
- **THEN** the item shows a success mark and was never shown running

#### Scenario: Unknown first status
- **WHEN** a new Claude tool call's first event has status `queued`
- **THEN** the item shows a neutral mark

#### Scenario: First seen declined
- **WHEN** Codex history holds a command item with status `declined`
- **THEN** the item shows a declined mark and was never shown running

#### Scenario: Claude update without status
- **WHEN** a Claude tool call is first seen through an update that carries no status
- **THEN** the item shows a neutral mark until a status arrives

#### Scenario: Malformed Codex item
- **WHEN** Codex sends a `commandExecution` item without a status
- **THEN** the host rejects it as it does today, and the new mapping adds no tool line for it

### Requirement: Sparse tool updates keep earlier normalized fields
The host SHALL send a category, verb or subject on an update only when that update states its source, and SHALL apply defaults such as category other only to a call's first event. The desktop SHALL keep a field's earlier value when an update omits it or sends it malformed. An update with `input` SHALL replace `input`, `inputClipped` and `subjectInput` together (absent means not clipped and no subject entry). An update with content SHALL replace `linesAdded`, `linesRemoved` and `diffFormat` together, clearing those it omits.

#### Scenario: Status-only update
- **WHEN** a Claude Read starts with kind `read` and a later update carries only status `completed`
- **THEN** the item still shows Read with its subject, now with a success mark

#### Scenario: Diff replaced by text
- **WHEN** a call's update with a diff carried 8 added and 2 removed, and a later update replaces the content with text and no diff fields
- **THEN** the item shows the text and no added or removed counts, while a status-only update in between kept the counts

#### Scenario: Input replaced
- **WHEN** a call's first event carries clipped input and a later update carries complete input
- **THEN** the item shows the complete input and no *clipped* mark
