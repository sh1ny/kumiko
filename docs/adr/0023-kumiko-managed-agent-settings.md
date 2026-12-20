# ADR 0023: Kumiko-managed agent settings

- **Status:** accepted
- **Date:** 2026-12-19
- **Source:** `profile-settings` proposal S3–S9 and design D2–D15.
- **Amends:** [ADR 0004](0004-runtime-adapters-and-session-identity.md) decision 2; [ADR 0012](0012-agent-session-transport-and-qualification.md) decisions 4 and 5; [ADR 0016](0016-native-omp-rpc-transport.md) decision 3; and [ADR 0018](0018-omp-approvals-and-private-host-tools.md) decision 1 for approval policy only.

## Context

Settings must report the permission mode the host actually applies. Until now, built-in profiles were read-only and any choice of approval policy came from runtime-specific configuration or a custom argv profile.

## Decision

1. Save one Permissions level for all agents, initially Full access. Each profile may follow it or override it. A profile can also set Model and Reasoning effort. An unset model or effort leaves the agent's own choice. The host resolves these settings once for each start or Continue. If an agent does not support a level, use the nearest stricter level it supports and name the substitution. If Kumiko does not apply or cannot confirm a level, never report that level as applied.
2. Edit built-in profiles by storing only changed fields against the detected profile ID. Compose edits with the detected launch at use time; Reset drops the edits. Retained edits without a usable detection are not launchable and do not become a default. Inherited environment and host-built `PATH` are not profile data.
3. Refuse profile arguments that set fields Kumiko manages for that runtime. Check the complete argv on save, start and Continue, including already-stored profiles; flag conflicts in the list and never rewrite stored argv. Set settings through the runtime's session interface only. Kumiko never writes the runtime's native config files.
4. For Claude Code, `settings` requires an exact adapter-version qualification entry and advertised `configOptions` in the session answer, not in `initialize`. If a load or resume answer has no options, the first settings reply must advertise them. After attach, set mode, model and effort in order. With Continue, wait for native restoration first. The chat is not ready until the adapter's last response confirms every requested value together. Only an unqualified new start offers **Start anyway**; it uses the adapter's own settings once and says so. Continue never uses that override.
5. For OMP, pass `--approval-mode`, `--model` and `--thinking` before the profile arguments. Admit versions at or above the higher of the existing protocol minimum and the settings minimum, established by separately owner-approved live settings probes. The first settings minimum is 19.8.4. Full OMP qualification still requires its own Windows desktop walk and does not gate admission. Do not introduce an exact-version allowlist. Kumiko chooses and passes the native mode; it does not sandbox OMP or enforce against user-installed extensions or native configuration outside the settings it overrides. The existing one-shot approval, decline and tool-delivery rules stay in force.
6. Codex uses its own config for these fields until Kumiko supports applying them. The form explains why they are disabled and the chat reports that Kumiko did not apply them.

## Consequences

A running chat keeps its settings. Each new run reports its own confirmed or passed settings, or why settings were not applied. The desktop waits for both readiness and that report before admitting a prompt. Existing profiles are not rewritten; new fields are unset after migration. An old profile with a managed argument needs an explicit edit before it can launch.
