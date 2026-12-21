# Modern Kotlin by version

Use every **stable** feature available in the project's Kotlin version when it makes the code
shorter or clearer at equal or lower cost. Experimental / preview features (`-X...` flags,
`@OptIn(Experimental...)`) only when the project already enables them. A project on an older
version gets code that compiles on that version.

When the project is newer than this table, read
[Kotlin what's new](https://kotlinlang.org/docs/whatsnew.html) for the missing releases first and
apply the same rules.

## Language

| Since | Feature | Use it for | Cost |
|---|---|---|---|
| 1.5 | `@JvmInline value class` | ids, units, typed primitives | none when non-null and non-generic |
| 1.5 | `sealed interface` | closed state / event hierarchies | none |
| 1.6 | `buildList` / `buildMap` / `buildSet` (stable) | building read-only collections | pass the capacity |
| 1.7 | Exhaustive `when` statements on sealed / enum / Boolean | no `else` branch | none |
| 1.7 | `T & Any` definitely non-null types | generic APIs without `!!` | none |
| 1.7 | Underscore for inferred type arguments | `foo<_, String>()` | none |
| 1.8 | `..<` ranges (stable in 1.9) | `for (i in 0..<n)` | none |
| 1.9 | `Enum.entries` | replace `values()` | avoids an array copy |
| 1.9 | `data object` | stateless sealed leaves, events | none |
| 2.0 | K2 smart casts (locals, `||`, inline lambdas, `catch` / `finally`) | drop redundant checks and `!!` | none |
| 2.0 | Compose compiler in the Kotlin repo (`org.jetbrains.kotlin.plugin.compose`) | Compose projects | strong skipping on by default since 2.0.20 |
| 2.1 | Guard conditions, non-local break/continue, multi-dollar interpolation (preview) | only with flags | none |
| 2.2 | **Stable:** guard conditions in `when` (`is X if cond ->`) | flatter reducers | none |
| 2.2 | **Stable:** non-local `break` / `continue` in inline lambdas | loops in inline helpers | none |
| 2.2 | **Stable:** multi-dollar interpolation (`$$"..."`) | JSON / templates with `$` | none |
| 2.2 | Context parameters (preview, `-Xcontext-parameters`) | only with the flag | none |
| 2.3 | **Stable:** nested type aliases | scoped aliases | none |
| 2.3 | **Stable:** data-flow-based exhaustiveness for `when` | no dead `else` | none |
| 2.3 | `return` in expression bodies with explicit return type | early returns in `= ...` bodies | none |
| 2.3 | Explicit backing fields (experimental, `-Xexplicit-backing-fields`) | `val x: StateFlow<T> field = MutableStateFlow(...)` | removes the `_x` pair |
| 2.3 | Unused return value checker (experimental, `-Xreturn-value-checker`) | catch ignored results | none |
| 2.4 | **Stable:** context parameters (`context(logger: Logger)`) | implicit dependencies the project already models this way | none |
| 2.4 | **Stable:** explicit backing fields | as above, no flag | none |
| 2.4 | **Stable:** `@all` meta-target, new use-site annotation defaulting | annotations on properties | none |
| 2.4 | Collection literals `[1, 2, 3]` (experimental, `-Xcollection-literals`) | only with the flag | same as `listOf` |
| 2.5 | **Stable:** unused return value checker on by default (`check`) | fix ignored results | none |
| 2.5 | **Stable:** `@IntroducedAt`, improved compile-time constants | library APIs, `const` expressions | none |
| 2.5 | Name-based destructuring (`only-syntax` default) | destructuring by property name | none |
| 2.5 | Full value classes, companion extensions / blocks (experimental) | only with flags | |

## Standard library

| Since | API | Note |
|---|---|---|
| 1.6 | `kotlin.time.Duration` stable | `5.seconds`, never raw millis |
| 1.9 | `HexFormat` (experimental) | stable in 2.2 |
| 2.0 | `AutoCloseable` in common, `use { }` in common | |
| 2.1.20 | `kotlin.concurrent.atomics` (experimental) | common atomics |
| 2.2 | `Base64`, `HexFormat` stable | no third-party Base64 |
| 2.3 | `kotlin.time.Clock`, `kotlin.time.Instant` stable | replace `kotlinx-datetime` `Instant` / `Clock` where only those are used |
| 2.4 | `kotlin.uuid.Uuid` stable (V4/V7 generation still experimental) | no third-party UUID in common code |
| 2.4 | `isSorted()`, `isSortedBy { }`, `isSortedWith(c)` | instead of `sorted() == this` (allocation) |
| 2.4 | `getOrPutIfNull` / `getOrElseIfMissing` family (experimental) | nullable-value maps |
| 2.5 | `kotlin.math.TAU` | |
| 2.5 | `onTrue` / `onFalse` / `ifOrNull` (experimental) | only with opt-in |

## Choosing between two valid forms

1. Correctness and readability first.
2. Then allocation: the form that allocates less on hot paths.
3. Then novelty: among equals, the newer idiom the project supports (e.g. `entries` over
   `values()`, guard conditions over nested `if` in `when`).
