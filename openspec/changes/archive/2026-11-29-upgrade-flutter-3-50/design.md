# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | CI installs one SDK, runs workspace and desktop checks, then builds separate host and desktop release artifacts and bundles them (`.github/workflows/ci.yml:41-71,115-125`). |
| T2 State | No | The change updates the Pub lockfile, not the user store or layout; ADR 0008 defines the unchanged host store and bundle boundary (`docs/adr/0008-sqlite-binding-for-the-local-store.md:19-26`). |
| T3 Concurrency | No | No new jobs or asynchronous runtime work. The CI matrix and step order stay as they are (`.github/workflows/ci.yml:16-28,52-71,115-138`). |
| T4 Boundaries | Yes | The desktop consumes a vendored terminal widget and the terminal search widget expects a `MaterialApp` above it (`pubspec.yaml:15-22`, `docs/adr/0010-terminal-engine.md:50,60`). Both sides of that boundary must use the same Material library. |
| T5 Volume | No | No new input, queue or work proportional to user data. |
| T6 Risk | Yes | The upgraded SDK builds the shipped app and host. CI's dependency audit and bundle checks remain required (`.github/workflows/ci.yml:55-56,115-130`). |

TIER: FULL

## Context

Mise supplies Flutter's bundled Dart to both the desktop and the pure-Dart packages (`mise.toml:1-8`, `pubspec.yaml:5-13`). CI installs from that file and resolves the workspace from the root (`.github/workflows/ci.yml:41-53`). The desktop has Flutter and Flutter test dependencies; the root lockfile currently records `test` 1.31.1, `test_api` 0.7.12, `test_core` 0.6.18, `analyzer` 13.3.0 and `vector_math` 2.4.4 (`packages/desktop/pubspec.yaml:10-31`, `pubspec.lock:20-27,741-764,853-860`).

The desktop entry point and its integration harness import SDK Material (`packages/desktop/lib/main.dart:1-6`, `packages/desktop/integration_test/terminal_surface_test.dart:1-12`). The integration test puts an `AlacrittySurface` under the app's Material widget boundary and checks scrollback search and pixel seams (`packages/desktop/integration_test/terminal_surface_test.dart:24-39,189-225,227-289`). The path override compiles the vendored Dart sources, although workspace analysis excludes `third_party/` (`pubspec.yaml:15-22`, `analysis_options.yaml:8-15`). The vendored generator is a dev dependency of that path package; it is not a Kumiko workspace member (`third_party/flutter_alacritty/pubspec.yaml:27-34`, `pubspec.yaml:8-13`).

The [Flutter 3.50.1 SDK source](https://github.com/flutter/flutter/blob/3.50.1/packages/flutter/lib/material.dart#L16-L20) recommends `material_ui`, and [`flutter_test`](https://github.com/flutter/flutter/blob/3.50.1/packages/flutter_test/pubspec.yaml) pins `test_api` 0.7.14. Blackgrid's release failed at `linearscan.cc:3013`; [its archived evidence](https://github.com/sh1ny/blackgrid/blob/18ee8041/openspec/changes/archive/2026-11-26-upgrade-flutter-3-50/evidence/2.1.md) identifies the deferred `final` captured by a closure. This is evidence of an SDK defect, not evidence that Kumiko hits it.

This change preserves the distinct release and test host entry points and the bundle layout (ADR 0008, `docs/adr/0008-sqlite-binding-for-the-local-store.md:19-26`), the terminal adapter boundary (ADR 0010, `docs/adr/0010-terminal-engine.md:50`), the test timing rules (ADR 0017, `docs/adr/0017-tests-never-gate-on-elapsed-time.md:21-41`), and the dependency audit (`openspec/specs/product-telemetry/spec.md:9-18`). These rules already have authoritative homes; this change does not amend them.

## Decisions

### D1: Resolve against the existing workspace lockfile

- **Choice:** Start with the committed lockfile; change only versions required by Flutter, `test` and Material. Verify the solution with `flutter pub get --enforce-lockfile` and use that mode for CI's initial workspace resolution so the checks exercise the vetted versions. Keep SDK minimum constraints where the dependencies still support them.
- **Rejected:** Upgrade the whole graph or add dependency overrides. Both make it harder to identify the cause of a regression.
- **Reversal cost:** low; revert the pin, manifests, lockfile and CI resolution together.
- **Important:** no; this keeps the existing workspace and tests the committed graph.
- **Chosen by:** agent.

### D2: Declare Material in the two consuming packages

- **Choice:** Use the official Material library directly in `desktop` and `flutter_alacritty`, including their callers and tests. Add explicit Flutter imports only where needed. Do not change widget code, widen the vendor patch beyond migration, or touch the generated Freezed output. List the new runtime packages and licence texts in the existing acknowledgements.
- **Rejected:** Add a forwarding library or keep duplicate SDK and standalone Material imports across the widget boundary. Neither is needed, and distinct Material types and inherited widgets can make the terminal fail under the desktop's `MaterialApp`.
- **Reversal cost:** medium; reverse both halves of the widget boundary together.
- **Important:** yes; the replacement ships in the desktop.
- **Chosen by:** user (S2); direct dependency declarations follow package ownership.

### D3: Use the existing hosted matrix for final evidence

- **Choice:** Check gaming before heavy local work. When the owner is gaming, use the existing PR matrix for format, analysis, tests, audit, integrations, and host and desktop builds. Keep a failure tied to its platform, target, commit and log. Diagnose an AOT crash before using S3; do not alter production compiler options or assume Blackgrid's function exists here.
- **Rejected:** Drop an OS, skip the release build or rely on passing JIT tests to judge the AOT build.
- **Reversal cost:** low; the verification can move between local and hosted execution without changing the SDK.
- **Important:** yes; the owner controls when heavy work may run locally.
- **Chosen by:** user.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | SDK and test | Flutter 3.50.1 and `test` 1.32.0 | Override Flutter's test API pin | medium | yes | user |
| S2 | Material and vendor generator | Migrate now; leave standalone generator and output alone | Defer imports or upgrade unused tooling | medium | yes | user |
| S3 | Known AOT failure | Reword only the proven trigger and file a removal issue | Skip release or change production compiler flags | low | yes | user |
| D1 | Lockfile resolution | Resolve narrowly and enforce the committed solution in CI | Upgrade unrelated dependencies or override versions | low | no | agent |
| D2 | Material ownership | Declare it in desktop and terminal packages | Local forwarding API or mixed libraries | medium | yes | user |
| D3 | Final verification | Keep all hosted checks; gate heavy local work | Drop a release target or rely on JIT | low | yes | user |

## Assumptions

- **A1:** The targeted Pub solve needs no unrelated version change. Verify on the target SDK and inspect the delta before accepting it (D1).
- **A2:** The new imports, framework and test runner preserve widget, terminal and host outcomes. Existing tests and the unchanged CI checks establish this, not import equivalence alone (D2, D3).
- **A3:** The AOT defect may or may not occur in a Kumiko build. Compile the existing release targets and record the result (S3, D3).

## Carried constraints

None. The upgrade adds no enduring constraint beyond the dependency declarations. The existing requirements cited in Context stay in force without edits.

## Diagrams (FULL)

```mermaid
flowchart TD
    Pin[mise Flutter and bundled Dart] --> Solve[Workspace Pub resolution]
    Solve --> Checks[Audit, analysis and tests]
    Checks --> Host[Release host build]
    Checks --> Desktop[Desktop integration and release build]
    Host --> Bundle[Desktop bundle]
    Desktop --> Bundle
```

```mermaid
flowchart LR
    App[Desktop MaterialApp] --> View[TerminalSurface]
    View --> Vendor[flutter_alacritty widgets]
    App --> Material[Standalone Material library]
    Vendor --> Material
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| SDK pin | Repository maintainer | Commit | Update mise pin | `mise.toml` |
| Resolved dependency graph | Pub | Commit | Resolve the edited manifests under the pinned SDK | `pubspec.lock` |
| Built host, desktop and bundle | CI runner for each OS | One job | Rebuild for the checked-out commit | Same-job outputs and logs |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| SDK and Pub | Download or constraints fail, or enforced lockfile disagrees | Diagnose the download, SDK or constraint; vet a new candidate before accepting it. | Download retry is safe; change inputs before repeating a failed solve. | Worker and CI |
| Analyzer and tests | New diagnostic or existing assertion fails | Identify the changed import or actual SDK behaviour. Fix mechanical breakage; ask the owner first about a non-mechanical change. | Repeat the affected check after the fix, not to obtain a green rerun. | Worker and CI |
| Release builds | Host or desktop does not compile, or bundle is incomplete | Keep the failed job evidence, apply S3 only for its matching crash, then prove the affected release target and the unchanged bundle job. | Rebuild from the corrected commit. | PR checks |

## Resource Bounds (FULL)

The upgrade adds no runtime queue, transfer or cache. The dependency inputs are the fixed workspace manifests and lockfile. CI keeps the same OS count, per-job steps and limits (`.github/workflows/ci.yml:16-28,52-138`); neither runtime work nor test deadlines grow with 10× or 100× user data as a result of the upgrade.

## Flow & State Gaps (FULL)

- A dry run identifies candidates, not tested versions. Vet any new selection before writing the solution; use the committed lockfile for the checks. Do not turn a resolver error into an opt-out from an SDK pin.
- CI can cancel an older run when a branch changes (`.github/workflows/ci.yml:12-14`). Report only the checks for the final PR head, recording the checked-out commit if CI built the PR merge commit.
- The release bundle uses the host and desktop built by the same job, not a previous run's output (`.github/workflows/ci.yml:70-71,115-125`). If one fails, the bundle is unverified.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that changes the decision |
|---|---|---|---|
| Pin and enforce the targeted workspace graph | Yes, with mise and Pub | Proves the existing jobs used the vetted packages | Conflicting required version needs a scope decision |
| Material compatibility shim | No | Both consuming packages can use the official package directly | An incompatible API needs an owner decision, not a shim by default |
| Source workaround for Dart #64917 | Only if the crash is confirmed | A release target may fail even while JIT tests pass | A clean build needs no workaround; a confirmed trigger activates S3 |
| New tests or changed goldens | No planned change | Existing tests cover the unchanged contracts | A proven gap or non-mechanical SDK difference goes to the owner |

## Risks / Trade-offs

- Flutter's `listen` dependency may surface a binding-dependent test failure. Check the original assertion and runner before changing setup. Preserve the assertion and obtain owner approval for changes beyond mechanical compatibility.
- Passing analysis does not prove terminal rendering. Keep the existing search and pixel checks and inspect an actual Windows build where permitted. If the upgrade changes what the window shows, obtain the owner's decision and post screenshot or clip evidence to the change's Itsaplan issue before calling it ready.

## ADRs

- **In force, constraining this change:** ADR 0008 (bundled host), ADR 0010 (terminal adapter), ADR 0017 (event-driven tests).
- **To record during apply:** none. The package move preserves the desktop–terminal and desktop–host contracts.
