# Spec Delta

## MODIFIED Requirements

### Requirement: The exit dialog lists every affected item

With affected items, the quit SHALL be held and one exit dialog SHALL list each item from every surface, shown or hidden, with its pane title, its workspace or Scratch, with the path when another workspace or Scratch has the same name, its kind and what is running: the agent's state, or up to three program names for a terminal. It SHALL offer **Stop** per item, **Stop processes and close**, and **Cancel**. While it is open the list SHALL follow the live state: an item that is no longer affected or ends leaves it. Source: direction "App exit resolves affected work per item", D7.

#### Scenario: Agent turn and terminal program

- **WHEN** the user quits while session A runs a turn and terminal T runs vim
- **THEN** the exit dialog lists A as *running a turn* and T with `vim`, each with **Stop**, and the window stays open

#### Scenario: Work in hidden surfaces

- **WHEN** workspace B is selected and the user quits while a chat in workspace A runs a turn and a terminal in Scratch runs vim
- **THEN** the exit dialog lists both, the chat with A's name and the terminal with *Scratch*, each with **Stop**

#### Scenario: Two workspaces with the same name

- **WHEN** the user quits with a busy terminal in each of two workspaces that are both named `app`
- **THEN** each item also shows its workspace's path

#### Scenario: A workspace named Scratch

- **WHEN** the user quits with a busy terminal in Scratch and one in a workspace named `Scratch`
- **THEN** each item also shows its path, the Scratch folder's for the first

#### Scenario: Item finishes while the dialog is open

- **WHEN** the exit dialog lists session A and terminal T, and A's turn ends on its own with no known active child work or uncertainty
- **THEN** A leaves the list, T stays, and nothing is sent to A

#### Scenario: Another quit while the dialog is open

- **WHEN** the exit dialog is open and the user closes the window again
- **THEN** the same dialog stays open with the same list, and no second dialog is shown

#### Scenario: Root finishes before child

- **WHEN** the root turn ends while a known child remains active and the exit dialog is open
- **THEN** the root item stays listed as delegated work until the child ends or the user stops the unit
