# Proposal

## Why

Upgrade the SDK before M2's next desktop changes so they start on the supported Material import. This serves the M2 Windows daily-driver milestone: the existing CI bundle build and dependency audit must pass with Flutter 3.50.1, while the milestone's ordinary development-task walk stays with the owner at milestone close.

## What Changes

- Pin Flutter 3.50.1 with bundled Dart 3.14.0 in `mise.toml`. CI uses that pin and resolves the workspace with `flutter pub get --enforce-lockfile` (design D1); the matrix and step order stay the same. `mise.toml` is the only active file with the old pin. Record the new versions in `CONTRIBUTING.md` (this repo has no README) and `openspec/config.yaml`; do not rewrite historical evidence or installed skills.
- Pin `test` 1.32.0 in each Kumiko workspace manifest that declares it. Flutter pins `test_api` 0.7.14; `test` 1.33.0 needs 0.7.15. Leave the standalone vendored `build_runner` declaration and its generated Freezed output unchanged, as the owner directed in Itsaplan item 93.
- Declare `material_ui` 1.11.1 in `desktop` and the vendored `flutter_alacritty` package, the two packages that import it. Migrate all 44 tracked Dart files that import Flutter's deprecated Material library, including tests and vendored terminal code. Record the vendor patch and the package licences. There is no Ember kit in this checkout.
- Preserve widget behaviour, data formats and CI checks. Stop for an owner decision if an SDK regression requires more than a mechanical fix. The owner separately authorised a narrow, behaviour-preserving workaround if [Dart SDK #64917](https://github.com/dart-lang/sdk/issues/64917) prevents an AOT build. Record the failure and open a `p1`, `risk:high` removal issue if the workaround is needed.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. Dependencies and compiler versions change; the existing desktop, terminal and host contracts do not. This change has no spec delta.

## Impact

`packages/desktop` and the terminal widget gain a runtime dependency. The five workspace members and root keep one Pub lockfile and one SDK; no Flutter dependency is added to the host, domain, protocol or containment manifests. [Blackgrid PR #146](https://github.com/sh1ny/blackgrid/pull/146) supplies migration and AOT evidence, not Kumiko's package or test scope.

### Dependency vetting

| Candidate | Released (UTC) | Role |
|---|---|---|
| [Flutter 3.50.1](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | 2026-11-20 | Desktop SDK |
| [Dart 3.14.0](https://storage.googleapis.com/dart-archive/channels/stable/release/3.14.0/VERSION) | 2026-11-04 | Dart archive date; bundled by Flutter |
| [`test` 1.32.0](https://pub.dev/packages/test/versions/1.32.0) | 2026-09-02 | Workspace test runner |
| [`test_api` 0.7.14](https://pub.dev/packages/test_api/versions/0.7.14) | 2026-09-02 | Flutter test SDK pin |
| [`test_core` 0.6.20](https://pub.dev/packages/test_core/versions/0.6.20) | 2026-09-02 | `test` dependency |
| [`listen` 1.0.1](https://pub.dev/packages/listen/versions/1.0.1) | 2026-07-31 | Flutter foundation dependency |
| [`material_ui` 1.11.1](https://pub.dev/packages/material_ui/versions/1.11.1) | 2026-11-16 | Standalone Material library |
| [`cupertino_ui` 1.1.7](https://pub.dev/packages/cupertino_ui/versions/1.1.7) | 2026-11-16 | Material dependency |
| [`intl` 0.20.3](https://pub.dev/packages/intl/versions/0.20.3) | 2026-06-25 | UI localisation dependency |
| [`flutter_localizations`](https://github.com/flutter/flutter/tree/3.50.1/packages/flutter_localizations) | 2026-11-20 | Bundled Flutter SDK package |

Pub.dev's package advisory feeds and [OSV](https://osv.dev/) exact-version queries found no applicable advisory for the hosted candidates above. [Flutter](https://github.com/flutter/flutter/security/advisories) and [Dart](https://github.com/dart-lang/sdk/security/advisories) SDK advisory lists showed none affecting these versions. Dart's [eMudhra CA](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp) and [Pub extraction](https://github.com/dart-lang/sdk/security/advisories/GHSA-q739-79rh-vmvp) advisories cover earlier SDKs. Vet each additional version selected by Pub before accepting the lockfile and record it here. The npm release-age hold does not apply to these SDKs or Pub packages.

### Branch gate

Specwright 0.39.1 found a clean, precreated Orca feature branch rather than a checkout on `main`. The manual gate verified that HEAD, local `main` and the freshly fetched `origin/main` matched at `689f45b8` (roadmap PR #54), no change of this name was active or archived, and OpenSpec resolved to this worktree. No shared install or branch switch was needed.

## Decision Making

DECISION_MAKING: autonomous
- **Source:** setting

### S1: Upgrade the SDK and workspace test runner together

- **Choice:** Use Flutter 3.50.1 with its Dart 3.14.0 and `test` 1.32.0. Keep `test` 1.33.0 out.
- **Rejected:** Override `test_api` to bypass Flutter's runner constraint.
- **Reversal cost:** medium; revert the SDK and lockfile together.
- **Important:** yes; CI builds and ships the pinned SDK.
- **Chosen by:** user.

### S2: Move Material imports now and leave the vendored generator alone

- **Choice:** Move desktop and vendored terminal imports in this PR. The owner said, “Leave it, move the imports (recommended)” about the vendored `build_runner` declaration.
- **Rejected:** Keep the deprecated library, or add standalone generator work that Kumiko does not use.
- **Reversal cost:** medium; the package declarations and imports move together.
- **Important:** yes; the replacement ships in the desktop bundle.
- **Chosen by:** user.

### S3: Keep the SDK pin if the known AOT crash occurs

- **Choice:** Confirm the crash and affected function, then reword only the construct that triggers it. Keep the same behaviour and file a removal issue for Dart 3.14.1 or later.
- **Rejected:** Change production compiler flags or skip the affected release build.
- **Reversal cost:** low; remove the local workaround and repeat the release check.
- **Important:** yes; the affected function is not known until the build runs.
- **Chosen by:** user.
