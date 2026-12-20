# codex-sessions Specification

## Purpose
Defines native Codex conversations in Kumiko, including safe control, recovery and attribution of delegated work while Codex owns execution and history.

## Requirements

### Requirement: Codex uses its native App Server connection

Codex sessions SHALL use the user's configured Codex App Server over private stdio, with no ACP intermediary or network listener. Each root session SHALL own its contained process tree. Native runtime configuration and sign-in SHALL remain user-owned. Source: owner decision 2026-11-10, amended direction D6 and D20.

#### Scenario: Start native Codex

- **WHEN** the user starts Codex with an available compatible profile in workspace A

- **THEN** one contained App Server starts in A, initialization completes before thread creation, and the desktop shows the saved native thread as Idle

#### Scenario: Initialization fails

- **WHEN** Codex exits, times out or returns malformed initialization data before thread creation

- **THEN** start fails visibly, no saved conversation is created, the per-run tool grant is revoked and containment is settled or reported unresolved

### Requirement: Codex capability claims name the native runtime version

The host SHALL associate claims with the exact Codex runtime version, protocol family and OS. Codex 0.166.0 or newer SHALL run without an exact-version allowlist. Features SHALL follow the implemented native contract and actual support, independently of recorded version evidence. Missing native support SHALL remain unavailable even when a version is listed. Source: ADR 0004 evidence rule as amended by this change.

#### Scenario: Qualified native recovery

- **WHEN** a supported Codex run implements the required native methods

- **THEN** it exposes Continue for that original native thread

#### Scenario: Unsupported recovery

- **WHEN** the runtime version is below the minimum or a required method is unsupported

- **THEN** Continue reports the version and reason, sends no prompt and leaves the saved record unchanged

### Requirement: Native turn acceptance and completion are distinct

The chat SHALL commit a user prompt only after bounded native admission. A successful turn-start response SHALL NOT mark a turn completed; native terminal events SHALL determine its outcome. Failed admission SHALL preserve composer text and create no user event. Duplicate native items SHALL NOT duplicate displayed content.

#### Scenario: Start acknowledgement precedes output

- **WHEN** turn start is acknowledged and reply events arrive later

- **THEN** the chat stays Running and appends the reply once in native order until the terminal turn event

#### Scenario: Native input is full

- **WHEN** the bounded native write queue cannot admit a prompt

- **THEN** Send is refused busy, the session remains Idle and the composer text is retained

#### Scenario: Native transport breaks after admission

- **WHEN** an admitted request's write fails even after a native response was received

- **THEN** the session becomes Failed and settles containment instead of returning to a usable Idle state

### Requirement: Codex approvals and questions require explicit answers

Codex command, file-change and permission approvals and structured questions SHALL identify their session and retain native choice semantics. Only explicit user answers, Stop, close, native retirement, visible capacity refusal or the command-approval unavailable refusal below SHALL resolve them; none SHALL grant automatically. Unsupported request kinds SHALL fail visibly without granting permission. Answers to retired requests SHALL be refused. Source: direction D37 and shared approval contract.

#### Scenario: Approve a command

- **WHEN** Codex requests command approval with an explicit nonempty valid decision list, or an ordinary command approval with absent/null `availableDecisions`

- **THEN** the explicit list is preserved exactly, or the ordinary absent/null case offers only native one-shot `accept` and `cancel`; no answer is sent before an explicit user choice or an existing lifecycle cancellation

- **AND** the selected native choice is returned once to the originating run/thread/turn/request, without adding a persistent choice to the absent/null fallback

- **AND** explicit command lists that are empty, non-lists, over the shared permission-option bound or contain a non-string/non-object entry, and absent/null lists on other command approval kinds or permission contexts, are visibly unavailable: native `decline` is sent once with a bounded notice, nothing is granted and the run continues; well-formed unknown decision values in explicit lists stay verbatim

- **AND** ordinary means `kind` absent or `command`, with `networkApprovalContext` and `additionalPermissions` absent or null; optional policy proposals add no persistent choices to that fallback (owner-approved clarification 2026-11-11, design D4)

- **AND** an explicit list containing objects keeps string option names unchanged, labels each object `Native option N` by original one-based position, and shows the complete JSON-encoded ordered native decision array in the redacted preview; opaque tokens retain exact original values and no new grant or automatic choice is introduced; objects use conservative allow_always classification and all permission display is literal selectable text, including backticks and newlines

#### Scenario: Complete decision details do not fit

- **WHEN** the complete redacted command details and decision array, string option names or other approval display fields cannot fit the unchanged shared field/count/encoded bounds
- **THEN** the request is cancelled once with a bounded visible notice, no partial-scope approval is offered and nothing is granted; indexing object labels never permits omitted decision details

#### Scenario: Answer a structured question

- **WHEN** Codex presents a question with choices and the user answers

- **THEN** its question identifier and answer reach the originating native request without starting an unrelated conversation

#### Scenario: Request is retired before answer

- **WHEN** a turn ends or its process exits before the user submits an answer

- **THEN** the controls are retired, a late answer is refused and no native write occurs

#### Scenario: Unknown native request

- **WHEN** a compatible runtime requests an unimplemented privileged operation

- **THEN** it receives an unsupported request response, the user sees the limitation and no operation is authorized automatically

### Requirement: Stop interrupts work without substituting process termination

Codex Stop SHALL cancel pending interactive requests and request native interruption of the active turn. Success SHALL require native completion reporting interruption. Refusal or timeout SHALL be visible and SHALL NOT be replaced by process termination. Confirmed close SHALL remain the separate contained-process cleanup action. Source: direction D7.

#### Scenario: Native interruption succeeds

- **WHEN** the user presses Stop during a Codex turn and Codex reports it interrupted

- **THEN** the session becomes Idle, history remains available and the App Server remains live

#### Scenario: Interruption cannot be confirmed

- **WHEN** interruption is unsupported or misses its deadline

- **THEN** Stop reports unsupported or timed out, does not claim Idle completion and does not kill the process

### Requirement: Steering is an explicit operation on the current turn

A compatible Codex session SHALL offer explicit steering during a running turn. Steering SHALL target that exact turn, retain unsent text on refusal and never start another turn as fallback. Ordinary Send SHALL remain disabled while Running. Steering text SHALL follow the same draft-removal and admission guarantees as Send.

#### Scenario: Steer running work

- **WHEN** the user explicitly steers active turn T and native admission and turn validation succeed

- **THEN** the input joins T once and the composer clears only if it still contains that submitted text

#### Scenario: Turn ended before steering

- **WHEN** T ends before the steer is accepted

- **THEN** steering is refused with the text retained and no new turn starts

### Requirement: Continue restores native history without executing it

Reopen SHALL start no Codex process. Explicit Continue SHALL validate the original target, runtime kind and native thread, resume only that thread and restore available history through the bounded event channel. It SHALL NOT replay prompts as new work, alter saved identity or silently create a replacement thread. Source: direction D7, D29-D30.

#### Scenario: Continue a saved thread

- **WHEN** the user continues a compatible saved Codex conversation

- **THEN** its available native history appears once, the session becomes Idle and no model turn or tool is initiated by restoration

#### Scenario: Missing native history

- **WHEN** the saved thread no longer exists in Codex history

- **THEN** Continue reports resume unavailable, retains the saved record and offers an explicit New session separately

#### Scenario: Empty native thread has no resumable history

- **WHEN** a saved thread created without a prompt has no native history on Continue

- **THEN** resume unavailable is shown and its saved record is retained

#### Scenario: Interactive capacity reached

- **WHEN** a new native interaction exceeds the pending request bound

- **THEN** it is refused or cancelled visibly without granting permission and accepted requests remain answerable

#### Scenario: Untracked child asks permission

- **WHEN** a child beyond the tracked identity bound sends an approval

- **THEN** it is refused visibly as untracked delegated work, never attributed to the root author or auto-approved

#### Scenario: Saved profile id now belongs to another kind

- **WHEN** a saved Codex chat used `work`, `work` was removed, an OMP profile now has the id `work`, and the Codex default `codex-main` is available, and the user chooses Continue

- **THEN** `work` is treated as missing, Continue resumes the same native thread with `codex-main`, and the OMP profile is never used

#### Scenario: Saved Codex profile removed, Codex default available

- **WHEN** the saved Codex profile is removed, the Codex default `codex-work` is available, and the Claude Code default is available too

- **THEN** Continue resumes that native thread with `codex-work` and never launches Claude

#### Scenario: Another runtime profile is the default

- **WHEN** the saved Codex profile is removed and the Codex default is missing or unset

- **THEN** Continue requires an explicit Codex profile selection and never launches Claude for that native thread

### Requirement: Delegated activity preserves child identity

The session event contract SHALL retain root, child, immediate parent and native thread identities for recognized Codex subagent activity. Child messages, plans and tools SHALL NOT become the parent's own reply. Unresolved relationships SHALL be visibly unknown rather than inferred from display names. Full child browsing and direct child controls are outside this change.

#### Scenario: Child emits output

- **WHEN** a recognized spawned child emits a message and tool updates

- **THEN** normalized events identify the child and parent, tool identities cannot collide across children, and the root chat shows an attributed delegated-activity summary

#### Scenario: Parent information is missing

- **WHEN** child output arrives before its relationship metadata

- **THEN** bounded pending attribution is resolved when metadata arrives or an unknown-child notice is shown without assigning it to the root author

#### Scenario: Nested and restored children

- **WHEN** native history contains a child and grandchild with proven parent relationships

- **THEN** restoration preserves those relationships and their original attribution without starting either child

### Requirement: Child requests retain root authority and truthful status

Recognized child approvals and questions SHALL be answerable through the root conversation with child attribution. They SHALL use the root run's authorization and immutable Kumiko target. Root close SHALL settle every descendant process. Unknown child outcomes SHALL NOT be displayed as completed successfully. Future child browsing SHALL not depend on copying native history into Kumiko storage.

#### Scenario: Child asks permission

- **WHEN** a child requests command approval

- **THEN** the root chat shows the child's identity and request, and answering routes once to the correct native child request

#### Scenario: Root closes during child work

- **WHEN** the user confirms root close while children are active

- **THEN** all child interactions are retired and the contained unit is settled or reported cleanup unresolved

#### Scenario: Child outcome is unknown

- **WHEN** the native connection is lost before a child completion is observed

- **THEN** its last known state is shown as unknown or disconnected, never successful

### Requirement: Real Codex qualification is recorded separately from regression tests

Each recorded Codex evidence section SHALL name version and OS and include launch/streaming, tools, command approval, Stop, close/descendant cleanup, MCP call and auth-required (pass with signature or unverified). Recovery, steering, structured questions and child attribution SHALL be separate optional observations. Fixtures SHALL NOT establish real observations. Missing observations SHALL NOT disable supported runtime features. M2 close SHALL require passing required Windows observations.

#### Scenario: Real Windows evidence passes

- **WHEN** the approved real-runtime walk records all claimed capabilities passing for one exact version on Windows

- **THEN** only that version/OS evidence is marked passed; later runtime versions remain admissible without new entries

#### Scenario: Tests pass but walk is unrun

- **WHEN** synthetic contract tests pass and the real walk has not run

- **THEN** the evidence states the missing checks without disabling supported runtime features

### Requirement: Codex updates do not require a Kumiko version allowlist

A valid Codex executable at or above 0.166.0 SHALL be admitted without a per-version registry update. Unknown additive data SHALL NOT prevent supported operations. Missing, inconsistent or below-minimum identity SHALL fail before native thread creation. Feature support SHALL be checked through supported contracts and ordinary native responses, never by starting paid turns as probes.

#### Scenario: Newer untested installed version

- **WHEN** installed Codex reports a valid version newer than the minimum with no evidence entry

- **THEN** it starts normally, supports the implemented feature contract, and evidence remains honestly labeled unverified for that version

#### Scenario: Experimental metadata changes in a newer version
- **WHEN** a newer Codex changes the shape of experimental child metadata
- **THEN** the run continues with delegated activity incomplete and its reason shown, while root prompts, approvals and Stop keep working

#### Scenario: Missing or invalid version

- **WHEN** the version probe returns missing or unparseable identity

- **THEN** launch is refused before thread creation with the version diagnostic

#### Scenario: Initialization version mismatch

- **WHEN** initialization reports a version different from the contained probe

- **THEN** start fails visibly and its unit is settled without creating a native thread

#### Scenario: Below minimum

- **WHEN** installed Codex reports a version below 0.166.0

- **THEN** the launcher names the minimum requirement and no native thread is created

### Requirement: Codex authentication stays native

Kumiko SHALL use native Codex sign-in and SHALL NOT manage provider credentials. A known authentication-required signature SHALL produce Codex-specific native sign-in guidance and explicit Retry. Unrecognized errors SHALL remain bounded native diagnostics without reusing Claude's classifier.

#### Scenario: Known Codex authentication failure

- **WHEN** a start or turn reports a signature established by real Codex authentication evidence

- **THEN** the pane names Codex native sign-in and offers explicit Retry without replacing saved identity

#### Scenario: Unknown auth-like diagnostic

- **WHEN** an unrecognized error mentions authentication

- **THEN** its native diagnostic is shown without falsely classifying it as the confirmed auth-required case

### Requirement: Codex session settings apply only when both peers support them

Every requirement of this change that sends Codex settings, creates a private temporary folder, prepares the sandbox or shows Codex session lines SHALL apply only when the desktop and the host both advertise the Codex session settings capability. Otherwise Codex sessions SHALL behave as before this change, with the user's Codex configuration authoritative. Source: design review, item 539.

#### Scenario: Older desktop with a newer host

- **WHEN** a desktop that does not advertise the Codex session settings capability starts or continues a Codex chat on a host that does

- **THEN** the thread start or resume sends no sandbox, approval, reviewer, model or effort, no private temporary folder is created, and no preparation runs

#### Scenario: Newer desktop with an older host

- **WHEN** a desktop that advertises the capability starts or continues a Codex chat on a host that does not

- **THEN** the chat starts and continues as before: profile settings are not sent, the existing Codex-owned settings line opens Send as before, and there are no verified Codex details, hook lines or preparation line

#### Scenario: Both peers support it

- **WHEN** the desktop and host both advertise the capability

- **THEN** the requirements on permissions, model and effort, the private temporary folder, sandbox preparation and hook display all apply

### Requirement: Codex permissions come from the profile

Negotiated Start and Continue SHALL use the profile Permissions override or the current all-agents level, initially Full access. The host SHALL send the mapped sandbox, approval and reviewer without editing Codex files. Workspace-write SHALL explicitly disable network access, verify that it is off and show this in the chat's verified settings. Source: owner amendment, 2026-12-20, item 583.

#### Scenario: Settings shown before Send opens

- **WHEN** a negotiated Codex start succeeds

- **THEN** a verified `runSettings` event carries the run's permissions, folder, model and effort, and the chat shows them before Send opens, even if a ready state arrives first

#### Scenario: Continue shows settings after restoration

- **WHEN** a negotiated Continue restores history, including history delivered slowly under flow control

- **THEN** no settings event is sent before the resume answer is verified and history restoration succeeds; Send stays disabled until the restored run is ready and the chat shows its permissions, folder, model and effort from `runSettings`

#### Scenario: Restoration fails after valid settings

- **WHEN** Codex's resume answer has valid settings and restoring the history then fails

- **THEN** no settings line is shown for that run, and Send does not open

#### Scenario: Continue after a run with other permissions

- **WHEN** a chat whose last run showed "Ask" is continued with a profile now set to full access

- **THEN** the "Ask" line is replaced by "Full access" from the restored run's `runSettings` event before Send opens

#### Scenario: Ask

- **WHEN** the profile's Permissions value is ask

- **THEN** the thread start names sandbox `read-only`, approval `on-request` and approvals reviewer `user`

#### Scenario: Default profile starts with full access

- **WHEN** the user starts a Codex chat with a profile that sets no Permissions value and the all-agents level is still at its initial Full access value

- **THEN** the thread start names sandbox `danger-full-access`, approval `never` and approvals reviewer `user`, and the chat shows "Full access"

#### Scenario: Unset profile follows the current all-agents level

- **WHEN** a Codex profile sets no Permissions value, the all-agents level is Ask at Start, and the user changes it to Accept edits before Continue

- **THEN** Start sends `read-only` and Continue sends `workspace-write`, both with `on-request` and reviewer `user`

#### Scenario: Profile overrides the all-agents level

- **WHEN** a Codex profile explicitly sets Ask while the all-agents level is Full access

- **THEN** Start and Continue use Ask

#### Scenario: Accept edits

- **WHEN** the profile's Permissions value is accept edits

- **THEN** the thread start names sandbox `workspace-write`, approval `on-request` and approvals reviewer `user`, explicitly disables workspace sandbox network access, and is refused if Codex reports it enabled

#### Scenario: Approve for me

- **WHEN** the profile's Permissions value is approve for me

- **THEN** the thread start names sandbox `workspace-write`, approval `on-request` and approvals reviewer `auto_review`, with the same network restriction and verification as Accept edits

#### Scenario: Continue keeps workspace sandbox network access off

- **WHEN** a chat is continued at Accept edits or Approve for me
- **THEN** the resume request explicitly disables workspace sandbox network access, and restoration is refused if Codex reports it enabled

#### Scenario: Continue uses the profile's current value

- **WHEN** a saved Codex chat started with full access is continued after its profile changed to ask

- **THEN** the resumed thread names sandbox `read-only` and approval `on-request`, and no model turn starts

#### Scenario: Codex reports other permissions than sent

- **WHEN** Codex answers a thread start with a sandbox mode, approval policy or approvals reviewer that differs from what Kumiko sent

- **THEN** the start fails visibly naming the requested and the reported values, no saved conversation is created, the tool grant is revoked, and the unit is settled or reported unresolved

#### Scenario: Continue reports other permissions than sent

- **WHEN** Codex answers a Continue with a sandbox mode, approval policy or approvals reviewer that differs from what Kumiko sent

- **THEN** Continue fails visibly naming both values, the saved record is unchanged, and no prompt is sent

#### Scenario: Codex reports a sandbox Kumiko cannot compare

- **WHEN** Codex reports a different sandbox, network access on, absent or malformed network verification for workspace-write, temp exclusion for workspace-write, roots outside the session folder, or a granular approval policy

- **THEN** the start or Continue fails visibly as a permissions difference, and the session does not run

#### Scenario: Continue answer lacks settings

- **WHEN** Codex answers a Continue without its sandbox, approval policy, approvals reviewer, model or cwd

- **THEN** Continue fails as malformed, the saved record is unchanged, the tool grant is revoked, the unit is settled or reported unresolved, and no settings are shown

#### Scenario: History fails after valid settings

- **WHEN** a Continue answer has the requested settings but its history fails validation

- **THEN** Continue fails visibly, no settings line is shown for it, and no turn starts

#### Scenario: Rejected start whose process does not end

- **WHEN** a start with Permissions accept edits fails on a permissions difference and the unit's processes cannot be confirmed ended

- **THEN** the start fails visibly, the unit is reported unresolved as any unresolved launch is, and its private temporary folder is kept

#### Scenario: Codex reports another working folder

- **WHEN** Codex answers a start or Continue in folder A with `cwd` B, matching permissions and no writable roots

- **THEN** the start or Continue fails visibly naming both folders, and the session does not run

#### Scenario: Codex reports another writable root

- **WHEN** Codex answers with a writable root other than the exact folder Kumiko sent, including another spelling of that folder

- **THEN** the start fails visibly as a permissions difference

#### Scenario: Codex refuses a value

- **WHEN** Codex rejects the thread start or Continue because of the sandbox, approval or reviewer value, for example an older Codex that does not know `auto_review`

- **THEN** it fails visibly with Codex's reason and the effective Permissions level named, and nothing is retried with another value

### Requirement: Codex Settings reports how Permissions will be applied

For a negotiated peer, `runtime/list` and Settings SHALL report the effective Codex Permissions level resolved by the same rule as Start and Continue, including whether the profile overrides the all-agents level. They SHALL describe the current profile settings, not retroactively change the settings of an open chat. Without negotiation, `runtime/list` and Settings SHALL report Codex-owned settings as not applied and show no effective Kumiko level. Source: owner amendment, 2026-12-20, item 583.

#### Scenario: Settings reports inherited or overridden permissions

- **WHEN** both peers advertise the capability, the all-agents level is Ask, one Codex profile has no Permissions override, and another sets Accept edits

- **THEN** `runtime/list` and Settings report inherited Ask for the first profile and overridden Accept edits for the second

#### Scenario: Settings with an older peer

- **WHEN** either peer lacks the capability, even if a Codex profile has a Permissions override

- **THEN** `runtime/list` and Settings retain the Codex-owned, not-applied report with no effective Kumiko level

### Requirement: Codex model and effort come from the profile

A session SHALL take the profile's model and effort when it starts or continues and keep them. Thread start and Continue SHALL send the model, and every turn the effort, only when the profile sets it. The built-in Codex profile's initial values SHALL be effort `medium` and no model; once edited, it SHALL follow its edited values. The chat SHALL show the reported model and the effort, labelled as the scenarios state. Source: owner, item 539; direction D20.

#### Scenario: Built-in profile

- **WHEN** the user starts a Codex chat with the unedited built-in Codex profile and sends a prompt

- **THEN** the thread start names no model, the turn names effort `medium`, and the chat shows the model Codex reported and effort `medium` marked as requested, whatever effort the thread reports as its default

#### Scenario: Edited built-in profile

- **WHEN** the owner edits the built-in Codex profile to model `gpt-6.3-astra` and effort `low`, then starts and later continues a chat with it

- **THEN** the thread start and resume name `gpt-6.3-astra`, and each turn names `low`

#### Scenario: No effort anywhere

- **WHEN** a chat whose profile sets no effort is continued and Codex reports no thread effort

- **THEN** no turn names an effort and the chat shows no effort

#### Scenario: Profile names a model

- **WHEN** a Codex profile names model `gpt-6.3-astra` and effort `low`

- **THEN** the thread start names `gpt-6.3-astra`, each turn names effort `low`, and the chat shows both

#### Scenario: Profile sets no effort

- **WHEN** a Codex profile sets no effort and Codex reports thread effort `xhigh`

- **THEN** no turn names an effort, and the chat shows `xhigh` marked as Codex's default

#### Scenario: Codex reports an effort outside Kumiko's profile choices

- **WHEN** a profile sets no effort and Codex reports `minimal` as its default

- **THEN** the run can become ready and open Send; the chat shows `minimal` as Codex default, carried as display text bounded to 32 characters, not a profile effort or a turn override

#### Scenario: Profile saved before effort existed

- **WHEN** a custom Codex profile saved before the effort setting existed starts or continues a chat

- **THEN** no turn names an effort, and the chat shows the effort Codex reports as its default

#### Scenario: Continue with an effort different from the thread default

- **WHEN** a saved chat whose profile sets effort `medium` is continued and Codex reports thread effort `xhigh`

- **THEN** the chat shows `medium` marked as requested, and the next turn names `medium`

#### Scenario: Continue with a model Codex refuses

- **WHEN** Codex rejects a Continue because the profile's model is not available

- **THEN** Continue fails visibly with Codex's reason, the saved record is unchanged, and no turn starts

#### Scenario: Profile edited during a session

- **WHEN** the user changes the profile's effort from `low` to `high` while a chat that started with it is open

- **THEN** that chat's next turn still names `low`, and a chat started afterwards names `high`

#### Scenario: Unknown model or effort

- **WHEN** Codex rejects the thread start or a turn because the profile's model or effort is not available

- **THEN** the start or the turn fails visibly with Codex's reason and the value it refused, and Kumiko does not retry with another model or effort

### Requirement: A sandboxed Codex session has its own small temporary folder

Windows workspace-write Codex SHALL get empty `TEMP` and `TMP` in Kumiko's verified owner-only root. POSIX keeps its launch environment. Cleanup SHALL reclaim only settled or absent units, without following observed links. Log and retry failed removals on every subsequent startup without elevation or workspace restriction. Swaps between check and use of the root entry or its contents are outside the guarantee. Source: owner amendment, 2026-12-20, item 583.

#### Scenario: Accept edits session

- **WHEN** a Codex session starts on Windows with Accept edits

- **THEN** the App Server gets exactly one `TEMP` and one `TMP` despite case variants in inherited or profile environment; both name the same new empty folder in the verified private root, and no other unit uses it

#### Scenario: POSIX does not use a private folder

- **WHEN** a Codex session starts with Accept edits on Linux or macOS
- **THEN** no private folder is created and its existing launch environment is unchanged

#### Scenario: Full access session

- **WHEN** a Codex session starts with full access

- **THEN** its `TEMP` and `TMP` are inherited unchanged and no private folder is created

#### Scenario: Session closed

- **WHEN** the session's unit is settled after close and nothing holds files in its folder

- **THEN** its private temporary folder no longer exists

#### Scenario: Folder cannot be removed at close

- **WHEN** deleting the folder fails after the unit is settled

- **THEN** the folder stays, the host reports it in its diagnostics, the failed deletion adds no restriction on new sessions in the workspace, and the next host start tries again and reports the folder if it still fails

#### Scenario: Link inside the folder

- **WHEN** a tool leaves a directory link or junction in the folder that points outside it

- **THEN** removal deletes the link itself and nothing outside the folder

#### Scenario: Spawn fails with its identity unconfirmed

- **WHEN** a session with Permissions accept edits fails to spawn and the host cannot confirm the process identity

- **THEN** the unit is marked unresolved as today, and its private temporary folder stays until that unit's cleanup is settled or confirmed

#### Scenario: Spawn fails cleanly and the folder cannot be removed

- **WHEN** a session with Permissions accept edits fails to spawn, the failure is confirmed clean, and deleting its folder fails

- **THEN** the start fails visibly, no ledger row is left for the unit, the folder is reported in diagnostics, and the next host start tries again

#### Scenario: The private root is unsafe at creation

- **WHEN** the private temp root is a link or junction or its owner-only permissions cannot be verified, and a session with Accept edits starts

- **THEN** the start fails visibly before Codex is launched, and nothing is created in the folder the link points to

#### Scenario: Folder cannot be created

- **WHEN** the host cannot create the private temporary folder

- **THEN** start fails visibly naming the folder and the reason, and the session does not fall back to the user's temporary folder

#### Scenario: Host died with folders left

- **WHEN** a host dies with private temporary folders on disk and a new host starts

- **THEN** after reconciling units the new host tries to remove each recognized folder whose unit has no ledger row, reports failures and continues sweeping other folders; it retries those failures on subsequent starts without restricting the workspace

#### Scenario: Another profile owns the folder

- **WHEN** two locked profiles have separate temp namespaces, or the namespace marker does not identify the profile opening it
- **THEN** each profile sweeps only its own verified namespace; a mismatched namespace is not used or swept

#### Scenario: Unit cleanup unresolved after a host death

- **WHEN** a new host starts and the unit owning a private temporary folder is unresolved, still pending, or has a surviving process

- **THEN** the folder is kept, and it is removed at a later start or close once that unit is settled or the user confirms its cleanup

#### Scenario: Folder replaced by a link

- **WHEN** a unit folder inside the verified root is observed to be a link or junction

- **THEN** removal deletes the link itself and nothing in the folder it points to; if the private root itself is observed to be a link, cleanup declines to traverse it

### Requirement: Kumiko prepares the Codex sandbox before the first prompt

On Linux and macOS, a `read-only` or `workspace-write` Start SHALL attempt one bounded, verified system command through Codex in the session folder under ordinary admission, without a model request. The chat SHALL show "Preparing Codex sandbox" while it runs. Preparation SHALL NOT hold a prompt or block the chat. Windows and Continue SHALL NOT prepare. Source: owner amendment, 2026-12-20, item 583.

#### Scenario: Windows omits preparation

- **WHEN** a sandboxed Codex chat starts on Windows
- **THEN** no preparation request or line appears; the chat can accept prompts once its verified settings arrive

#### Scenario: Prepared before the prompt

- **WHEN** a Codex chat with Accept edits starts on Linux or macOS and preparation finishes before the user sends a prompt

- **THEN** exactly one preparation command ran in that folder with the session's sandbox, no model request was made for it, and the first turn starts with no preparation line shown, when request admission had room for it

#### Scenario: Prompt sent during preparation

- **WHEN** the user sends a prompt while preparation runs

- **THEN** the prompt is admitted or refused busy by the same rules as without preparation, with preparation counting as one pending native request; an admitted turn starts at once, the chat shows "Preparing Codex sandbox" until preparation ends, and Stop is admitted or refused busy by the same rules

#### Scenario: Preparation skipped as busy

- **WHEN** a session eligible for preparation starts while more than 8 native requests are pending, or request admission or the serialized writer refuses the preparation request

- **THEN** no preparation command is sent or retried, the chat shows that preparation was skipped as busy, and turns start normally

#### Scenario: Full access needs no preparation

- **WHEN** a Codex chat starts with full access

- **THEN** no preparation command runs and no preparation line is shown

#### Scenario: Preparation fails or does not answer

- **WHEN** the preparation command fails, Codex does not support it, or the host's preparation deadline passes with no answer

- **THEN** the chat shows that preparation failed, is unsupported or did not answer, with Codex's reason when there is one, a later answer changes nothing, and turns start normally

#### Scenario: System executable missing

- **WHEN** the host cannot find the verified system executable for the preparation command

- **THEN** no preparation command runs, the chat shows that preparation was skipped and why, and turns start normally

#### Scenario: Continue

- **WHEN** the user continues a saved Codex chat with Permissions accept edits

- **THEN** no preparation command runs, and history is restored without starting any tool

### Requirement: Codex hook runs are shown with their durations

The chat SHALL show the hooks Codex reports for the session start and the latest turn, each with its event, status and duration, while it runs and after it ends. A failed or blocked hook SHALL be shown with its status. Hook runs SHALL be shown in the pane's session lines, not as transcript items. Source: item 539 report, technique 5.

#### Scenario: Hooks before the first answer

- **WHEN** Codex reports a `sessionStart` hook that took 5.6 s and a `userPromptSubmit` hook that took 15.9 s

- **THEN** the chat shows both hooks with their events and durations, and the transcript has no item for them

#### Scenario: Hook still running

- **WHEN** Codex reports a hook started and has not reported it completed

- **THEN** the chat shows that hook as running with its event

#### Scenario: Turn hook before the turn is acknowledged

- **WHEN** a `userPromptSubmit` hook starts and completes before Codex answers the `turn/start` it belongs to

- **THEN** after the answer the chat shows that hook in the new turn's line

#### Scenario: Turn refused with hooks waiting

- **WHEN** Codex refuses a turn after hook notifications for it arrived

- **THEN** waiting turn-scoped hooks are not shown; a verified-root `sessionStart` hook remains in the session group

#### Scenario: Session start hook belongs to the session group

- **WHEN** Codex reports a root `sessionStart` hook, including when its turn ID is absent, unacknowledged or belongs to the first turn after Continue

- **THEN** the chat shows it in the session group once the root is verified, and the next sent turn does not clear it; `userPromptSubmit` and `stop` hooks stay scoped to their turn

#### Scenario: New turn without hooks

- **WHEN** turn 1 reported hooks and turn 2 reports none

- **THEN** after turn 2 starts the chat shows no turn hook line

#### Scenario: Late completion of an earlier turn's hook

- **WHEN** a hook of turn 1 completes after turn 2 started

- **THEN** turn 2's hook line is unchanged, and turn 1's hook is no longer shown

#### Scenario: Hook failed

- **WHEN** Codex reports a hook completed with status `failed`

- **THEN** the chat shows the hook as failed, with Codex's status message when the run carries one

#### Scenario: Completion arrives twice or before its start

- **WHEN** Codex reports a hook's completion before its start, or reports the same completion twice

- **THEN** the chat shows that hook once, as completed, and while that run is among the 32 the session keeps for its group, a later start notification does not show it as running again

#### Scenario: Late start after the run was evicted

- **WHEN** a group has seen 33 completed hooks and a delayed start arrives for the first one

- **THEN** that hook may be shown as running again, and the chat still shows at most 16 hooks with the others counted as omitted

#### Scenario: Seventeen running hooks

- **WHEN** a turn has 17 hooks running at once

- **THEN** the chat shows 16 of them and says 1 more is omitted

#### Scenario: Hook completes after its turn ended

- **WHEN** a turn ends and one of its hooks completes before the user sends the next prompt

- **THEN** the chat shows that hook as completed in the turn's line

#### Scenario: More hooks than shown

- **WHEN** a turn reports more than 16 hook runs

- **THEN** the chat shows 16, running first and then the newest completed, with a count of the hidden ones

#### Scenario: Malformed hook notification

- **WHEN** a hook notification lacks its run identity or event, or a `userPromptSubmit` or `stop` hook lacks its turn ID

- **THEN** it is ignored with a bounded diagnostic, and the turn continues

### Requirement: Kumiko adds no setting that turns off Codex hooks

Kumiko SHALL NOT add a hooks override at launch or thread config that disables hooks, and SHALL pass the profile's own arguments unchanged. Source: owner decision on hooks, item 539.

#### Scenario: User's hooks stay on

- **WHEN** the user's Codex configuration enables hooks and a Codex chat starts or continues with a profile whose arguments contain no hooks setting

- **THEN** the App Server's arguments and the thread start or resume carry no setting that turns hooks off, and the user's Codex configuration files are unchanged

#### Scenario: User's own hooks argument

- **WHEN** a custom Codex profile's arguments include `-c features.hooks=false`

- **THEN** Start and Continue pass the profile's arguments unchanged and in order, and Kumiko adds no hooks setting of its own
