# Spec Delta

## ADDED Requirements

### Requirement: A terminal starts in its workspace or in the Scratch folder
A terminal view bound to a workspace SHALL start in that workspace's directory unless its profile sets a working directory. A terminal bound to no workspace, opened in Scratch, SHALL start in the Scratch folder, `Kumiko/scratch` in the user's home directory, unless its profile sets one. Kumiko SHALL create that folder when it is missing. Source: D57.

#### Scenario: Open a terminal in a checkout
- **WHEN** the user opens a terminal bound to the workspace `C:\src\kumiko`, from the launcher with that workspace selected or by splitting a pane bound to it, with a profile that sets no working directory
- **THEN** the shell's working directory is `C:\src\kumiko`

#### Scenario: Open a terminal in Scratch
- **WHEN** the user chooses **New terminal** in Scratch on first launch, with no Scratch folder yet
- **THEN** the folder is created and the shell starts in it, with no project, server or network prompt

#### Scenario: Scratch folder already holds files
- **WHEN** the user opens a terminal in Scratch and the Scratch folder exists with files in it
- **THEN** the shell starts there and the files are unchanged

#### Scenario: Scratch folder does not answer
- **WHEN** creating or opening the Scratch folder does not finish within the host's folder deadline
- **THEN** the launch is refused with the folder's path and that it did not answer, and no shell starts when the folder answers later

#### Scenario: Scratch folder cannot be created
- **WHEN** the user opens a terminal in Scratch and the Scratch folder cannot be created, for example because a file has its name
- **THEN** the launch is refused with the folder's path and the reason, and no shell is started in another folder

#### Scenario: Workspace is unavailable
- **WHEN** the user opens a terminal for a workspace shown as *unavailable*
- **THEN** the launch is refused with the reason that the workspace directory is unavailable, and no shell is started

### Requirement: Coding-agent CLIs run in any terminal without an adapter
The user SHALL be able to run an installed coding-agent CLI such as Claude Code, Codex or OMP in a terminal as ordinary terminal work, with no project, repository, team account or Chat UI adapter, and with the left sidebar visible or collapsed.

#### Scenario: Run Claude Code in a Scratch terminal
- **WHEN** a user with no project or workspace starts `claude` in a Scratch terminal
- **THEN** the CLI runs with normal input and output in the terminal, and no adapter or mode change is required

#### Scenario: The CLI is not installed
- **WHEN** the user types the name of a CLI that is not installed
- **THEN** the shell's own not-found error is shown in the terminal, and the terminal stays usable

## REMOVED Requirements

### Requirement: A terminal in a workspace starts in that workspace
**Reason**: Personal and its home-directory default are gone (D57).
**Migration**: "A terminal starts in its workspace or in the Scratch folder" keeps the workspace rules and starts other terminals in the Scratch folder.

### Requirement: Coding-agent CLIs run in a terminal without an adapter
**Reason**: Its scenario was named after Personal.
**Migration**: "Coding-agent CLIs run in any terminal without an adapter" keeps the same behaviour, with Scratch in Personal's place.
