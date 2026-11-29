# Tasks

## Test map

No spec delta or planned behaviour change. Keep the existing assertions for desktop startup, terminal search and rendering, and the host release contract. If a check exposes behaviour that needs to change, stop for the owner before editing it and capture the failing case before writing the fix. ADR 0017 applies to any test touched.

## 1. Upgrade the toolchain and migrate Material

- [x] 1.1 [evidence] Verify A1: pin Flutter 3.50.1 and `test` 1.32.0 in the root and five workspace manifests. Add `material_ui` 1.11.1 to `desktop` and `flutter_alacritty` for the combined Pub solve. Confirm `mise exec -- flutter --version` reports Dart 3.14.0. Use a Pub dry run from the root, check every changed or added version against advisories and its release date, and record the chosen graph in the proposal. Accept only required changes. Confirm `test_api` 0.7.14, `test_core` 0.6.20 and no `test` 1.33.0 or `build_runner` in the workspace. Commit the generated lockfile, verify it with `mise exec -- flutter pub get --enforce-lockfile`, and use that flag for the existing CI resolution step (D1). Record versions and commands in evidence/1.1.md.
- [x] 1.2 Apply S2/D2 to the 36 desktop and eight vendored Dart files. Keep widget logic, assets and assertions unchanged. Keep the vendor-only `build_runner` and generated Freezed file unchanged. Check that no tracked Dart import points at the old Material library. Check the terminal adapter boundary against ADR 0010. Record the vendored import and manifest patch in its `KUMIKO.md`. Update the SDK versions in `CONTRIBUTING.md` and `openspec/config.yaml`; add the resolved runtime package notices to `ACKNOWLEDGEMENTS.md` and keep historical evidence unchanged.
- [x] 1.3 [evidence] Check A2 and A3; run the gaming check before heavy local work. Use the existing analyzer, dependency audit, tests and release targets. On a gaming result, run only light local checks and leave the equivalent heavy checks to the hosted PR matrix. Verify the same host entry points and bundle layout, terminal search and rendering, existing assertions and test rules, and dependency audit. The corresponding ADRs and product-telemetry spec stay unchanged. If a non-mechanical regression appears, stop for the owner. If a release target hits Dart SDK #64917, identify the function, capture the same failing AOT target, make only the authorised behaviour-preserving rewrite with the upstream issue comment, and recheck that target and its relevant existing tests. File the removal issue as `p1` and `risk:high`. Record which checks ran and which still need the PR in evidence/1.3.md.

## Workflow follow-up

- Run the independent pre-ship review on the implementation commit. Open the PR as KintsugiBot and request the configured GitHub review.
- Verify CI on Windows, Linux and macOS, including both host targets, the real desktop integration tests and the bundled release artifact. Record any new lint, deprecation, test, rendering or AOT result. If the known AOT failure first appears in CI, apply the same S3 procedure before readiness. Existing Linux and macOS green checks are not daily-driver qualification.
- Once the initial PR checks and reviews settle, archive the change on the PR branch. Watch the archive head's checks and report that head, the PR link and any manual Windows smoke check still useful to the owner. Do not merge.
