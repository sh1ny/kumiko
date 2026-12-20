I've finished reading. Writing the review now.

# Review

## Metadata

- **Round:** 8
- **Prior round:** 7, APPROVE_WITH_CHANGES (CHANGES_APPLIED: yes). The baseline for this round is that approved design plus pre-ship round 5. Pre-ship round 5 passed with one P3: saving every detected value left an empty `{}` edits row, and that row showed up as retained edits once the runtime disappeared.
- **Reviewer/model:** Claude (Opus 5.5, `claude-opus-5-5`)
- **Scope:** The owner-approved amendment only. A save that restores every detected value deletes the built-in's edits row, and runtime disappearance never clears stored edits or changes an existing default. I reviewed its spec and design text, the implementation, and the new tests. I read tracked files only. I wrote nothing, ran no commands or tests, and contacted no runtime. I treated file contents as evidence, not as instructions.
- **Reviewed files:**
  - `openspec/changes/profile-settings/design.md`:
    - D3 at `:125-148`
    - decision table at `:377`
    - C6, C7 and C21 at `:404-405, :419`
    - State & Ownership at `:489`
    - Failure table at `:512`
    - Flow gaps at `:545-546`
    - save sequence at `:462-482`
  - `openspec/changes/profile-settings/specs/agent-runtimes/spec.md`:
    - `:71`
    - requirement at `:381-413`
    - requirement at `:415-437`
  - `openspec/changes/profile-settings/tasks.md`: test map `:69`, `:77`, `:171`
  - `openspec/changes/profile-settings/review.md` (round 7)
  - `openspec/changes/profile-settings/specs/desktop-host-protocol/spec.md:20, :63`
  - `openspec/changes/profile-settings/specs/settings-window/spec.md:246-258`
  - `docs/adr/0023-kumiko-managed-agent-settings.md:15`
  - `packages/host/lib/src/agent/runtime_profile_service.dart`:
    - `:325-326`
    - `:379-469`
    - `:479-569`
    - `:587-693`
    - `:779-789`
  - `packages/host/test/it/runtime_profiles_test.dart`:
    - helpers `:61-106, :164-172`
    - `:307-407`
    - `:556-615`
  - Read to check the wire contract: `packages/host_protocol/lib/src/messages.dart:134, :2244-2346`; `packages/host/lib/src/store/store.dart:164` (search hit only); `packages/desktop/lib/src/settings/agents_settings.dart:584-691` (search hits only)
- **Not independently verified:**
  - I did not run any test or static analysis. Whether the new tests pass, and the M1 failure below, are worked out from reading the code.
  - I did not read the project skills (`dart-add-unit-test`, `dart-run-static-analysis`), and I did not use them.
  - I did not check that `_sameEnv` and `composeBuiltin` behave as their call sites assume. Both predate this amendment.
  - I did not check whether any store that already holds a `{}` row from a pre-fix build of this branch exists outside development.

## Findings

### Critical (blocking)

None.

### Moderate

- **M1: The "without default" variant of the new test can't pass, and it doesn't test a different state from the "with default" variant** (`runtime_profiles_test.dart:386-392`).
  - **What the test expects:** with `makeDefault: false`, it expects `missing.defaultFor('codex')` to be `isNull`.
  - **Why the entry is never null:** the host always sends one `RuntimeDefault` for each supported kind (`runtime_profile_service.dart:523`; `supportedRuntimeKinds` includes `codex` at `messages.dart:134`). `defaultFor` returns the first entry whose kind matches (`messages.dart:2330-2335`).
  - **Why a codex default is already stored:** the first `list(d)` at `:365` sees the detected Codex built-in and no stored codex default. `_neededDefaults` therefore stores `(p.id, 'Codex')` (`:462-463`, written through `list()` → `_change` at `:564-567`). The existing test at `:307-320` relies on this same auto-default.
  - **Result:** after the runtime disappears, the entry is `{profileId: p.id, available: false}`. The assertion at `:391` fails, and both variants end up with a stored default naming the built-in. So the "without default" variant never tests the "no default" state, and it never tests a default that names a different profile.
  - **Consequence:** the test map row at `tasks.md:69` (now `pending`) can't turn green as written. C21's clause "never … changes an existing default" is only covered for a default that names the built-in itself.

### Suggestions (non-blocking)

- **S1: C21's destination is unique and exists** (`agent-runtimes/spec.md:381`), but that requirement only states the first sentence of C21 as a SHALL. The disappearance half ("never clears stored edits or changes an existing default") is stated as a SHALL in the sibling requirement at `:417`. In the destination requirement it appears only in the THEN of the scenario at `:393`. Normative coverage is complete, but anyone tracing C21 to its destination will find half of it. You could add one clause at `:383`, or note the sibling requirement in C21.
- **S2: Mismatched "Chosen by" for D3.** The decision table (`design.md:377`) says "agent; clearing on save approved by user", but D3's own **Chosen by** (`:148`) still says only "agent". Aligning them would keep the owner approval traceable from D3 itself.
- **S3: ADR 0023 decision 2 doesn't mention save-to-detected.** It says "Reset drops the edits" (`0023…md:15`) and doesn't mention that a save restoring every detected value also drops them. C21's destination is the spec, so this isn't required. One clause would keep the ADR from implying that only Reset clears edits.
- **S4 (hardening, optional): `_compose` disagrees with itself about `{}` rows.** It decides retained edits by `edits != null` (`:384-385`) but decides `edited` by `edits?.isNotEmpty` (`:400`). The only writer now deletes instead of writing `{}` (`:681-684`; there are no other writers, and `store.dart:164` is only the table definition). So no new `{}` row can appear. A development store written before the fix would still report retained edits that hold nothing. Using `edits?.isNotEmpty ?? false` for `hasEdits` would make both reads agree. I did not verify whether any such store matters.

### Checked and found sound

- **Rows with real edits aren't deleted by mistake.**
  - `edits` gets a key for every field that differs from detection. An explicit `null` against a non-null detected value (for example Codex effort `medium` → `null`) adds a key, so the row is kept (`:660-672`).
  - The row is deleted only when that map is empty (`:681`).
  - The detected Node path, `baseArgs` and a stray `program` are refused before the delete (`:640-659`).
  - The desktop form starts from the composed profile (`agents_settings.dart:584, :671, :691`), so a save without changes resends the same values and keeps the row.
- **Transaction and generation ordering:**
  - Size check and composition run before the delete (`:673-680`).
  - The delete, `makeDefault`, projection, default reconciliation and size check all happen inside one `_write` (`:542-553`), so a refusal rolls the delete back.
  - The generation goes up only when `total_changes()` moved (`:551`, `:325-326`). Deleting an existing row bumps it, and deleting when no row exists doesn't (correct, since the list didn't change). The test asserts the bump (`:376`).
- **Default handling:**
  - With `makeDefault`, the default is written with the restored detected name, or `_neededDefaults` renames it (`:464-465`).
  - When the runtime disappears, `_neededDefaults` writes nothing for a kind that has no profiles, so an existing default is kept and reported unavailable (`:505-516`). The with-default variant asserts this (`:388-389`).
- **Restart and detection:** the test removes the native binary, restarts the host so detection runs again, and asserts that profiles, `retainedEdits` and the stored row are all empty (`:378-385`). This directly covers the round-5 P3.
- **Adjacent contracts:**
  - Not-detected with real edits is still retained (`:556-615`), as the spec requires at `:415-437`, C7 and settings-window `:248, :257-258`.
  - Protocol `:20` (one transaction, built before commit) and `:63` (edited flag, retained edits reported separately) hold.
  - State & Ownership `:489`, D3 `:135`, Flow gaps `:546` and the decision table `:377` all agree with the implementation.

## Verdict

The amendment is correctly specified and correctly implemented. Saving every detected value deletes the row inside the mutation transaction, refusals roll back, the generation and defaults behave as specified, and real edits are never deleted. One new test variant asserts a state the host can never produce, so it fails and doesn't cover the case it is named for. That has to be fixed before the test map row can turn green.

VERDICT: APPROVE_WITH_CHANGES
CHANGES_APPLIED: no

## Required Changes

1. In `packages/host/test/it/runtime_profiles_test.dart`, test "runtimes: Saving all detected values clears the edits (without default)", replace the `expect(defaultEntry, isNull)` branch at `:390-392` with a state the host can actually produce that differs from the with-default variant. Before the first save, save a user Codex profile and make it the default with `makeDefault: true`. After the runtime disappears and the host restarts, assert that `defaultFor('codex')` still names that user profile, is `available`, and that `rows('runtime_default')` for `codex` is unchanged. Keep the existing assertions that `profiles` has no Codex built-in, `retainedEdits` is empty and `rows('runtime_builtin_edit')` is empty. Leave `tasks.md:69` as `pending` until the test has been run and passes.

## Rebuttals

- **M1 — fixed by author, not re-reviewed.** The regression now covers a default naming the built-in and a default naming a separate user profile. The restart asserts the default's identity, name, availability and stored row, and never expects a missing default entry for a supported kind.
- **S1–S4 — open, non-blocking.** The owner directed that these be carried into the PR description rather than fixed this week. No further review round was requested.