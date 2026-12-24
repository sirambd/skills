---
name: kotlin-code-quality
description: "Source organization, visibility, imports, testability and release-readiness rules for any Kotlin, Android or KMP codebase. Use when adding files, refactoring, cleaning up, preparing a maintenance or release PR, or reviewing structure. Not for performance details (kotlin-optimization) or Compose structure (compose-craft)."
license: Apache-2.0
metadata:
  author: sirambd
  version: "1.0.0"
  last-updated: "2026-12-21"
  keywords: [kotlin, multiplatform, android, maintenance, refactoring, release, review]
---

# Kotlin code quality

Read the project's `AGENTS.md` / `CLAUDE.md` / `CONTRIBUTING.md` first: project rules win over this
skill. This skill complements `kotlin-optimization` and `kotlin-coroutines`.

## 1. File organization

- **One top-level class, interface, enum or data model per file**, named after it. Small private
  helpers used only by that declaration stay in the same file.
- Feature-first packages (`feature/articles/list`, `feature/articles/detail`), not layer-first
  (`ui/`, `viewmodels/`, `models/` holding every feature).
- File-local constants and helpers live with their only owner; move them only when a second file
  really needs them.
- Navigation keys / route types in their own files; `@Serializable` names and shapes stay
  compatible with saved state.
- No empty compatibility files, stale demos, duplicate implementations or commented-out code left
  after a migration.

## 2. Visibility and API surface

- `private` for a single file, `internal` for a Gradle module, `public` only for what another module
  calls. In libraries, enable explicit API mode (`kotlin { explicitApi() }`).
- KMP: platform shells (`androidApp`, iOS app) depend on one shared facade module when the project
  has one; they do not import internal feature modules directly.
- Data classes for values, `enum` for closed choices without data, `sealed interface` for closed
  hierarchies with data.

## 3. Kotlin cleanliness

- All imports at the top, sorted, unused ones removed. No fully-qualified names inside
  implementations: import the type.
- Keep delegated-property imports (`getValue` / `setValue`) when `by` is used; text-based unused-import
  tools do not see them.
- No redundant named arguments, explicit types the compiler infers obviously, or `Unit` returns.
- KDoc explains **why**, not what. No comment repeating the code.
- Follow the project's formatter (ktlint / ktfmt / detekt config) instead of personal style.

## 4. Small, pure, testable

- Business decisions are top-level pure functions (`nextStepFor(status, role)`,
  `groupByDay(events, timeZone)`), tested with `kotlin.test` in `commonTest` (or `test` on JVM).
- ViewModels and repositories receive their dependencies through the constructor; fakes over mocks
  for repositories.
- A style-only PR never changes behavior, SQL, permissions or domain transitions.

## 5. Delivery gate

Before marking a PR ready, run what the project defines (look in `AGENTS.md`, CI workflows,
`scripts/`), typically:

1. Unit tests of every touched module (`./gradlew test`, `:module:testDebugUnitTest`,
   `allTests` / `testAndroidHostTest` for KMP).
2. Lint / static analysis (`lint`, `detekt`, `ktlintCheck`) with no new warning.
3. Debug **and** release builds (`assembleRelease` catches R8 / shrinker issues).
4. iOS framework / app build for KMP when shared code changed.
5. Manual review of the flows the change touches: lifecycle (background / foreground), offline,
   login / logout, rotation and large screens for UI.

If a check cannot run, write **not executed** in the PR and keep it draft. Never claim a build,
test or performance result without having it.
