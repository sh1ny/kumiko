# Proposal

Status: drawing awaiting owner approval. The rest of the plan is written after the owner gate.

## Why

The owner wants a Settings window for Kumiko, like Orca's: a window with sections, not a panel squeezed into the main page (2026-12-19). Its first section holds the agents' runtime profiles: built-in profiles that can be edited, one Permissions level for every agent, and per-agent options. The grouped runtime profiles list from `per-agent-default-profiles` moves into it. This change was split from `per-agent-default-profiles` after its third design review, and it must close that review's critical findings. One example: a stored argument such as `--approval-mode yolo` could override the Permissions level the window shows.

The drawing for the owner gate is `design/profile-settings/index.html`, with screenshots in `design/profile-settings/screens/`.

## Branch gate

The Specwright branch gate was checked by hand, following the owner's rule for Kumiko. This worktree was already on `feat/profile-settings`, which was clean and at main `8eb26cf3fb`, and no archived change has this name. The gate stopped only because the checkout was not on main.
