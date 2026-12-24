---
name: kotlin-optimization
description: "Write lean, allocation-aware, modern Kotlin in any Kotlin, Android, KMP or backend project. Use for any Kotlin code written or reviewed: no intermediate collections, no useless allocation, boxing or code, pre-sized builders, and the newest Kotlin features the project's version supports, chosen only when they are at least as efficient. Not for coroutine architecture (see kotlin-coroutines)."
license: Apache-2.0
metadata:
  author: sirambd
  version: "1.0.0"
  last-updated: "2026-12-21"
  verified-against: "Kotlin 2.5.0"
  keywords: [kotlin, performance, memory, allocation, collections, modern-kotlin, kmp]
---

# Kotlin optimization

The rule behind every section: **no useless code, no useless allocation.** Use the newest Kotlin
the project supports, but a feature is chosen because it is clearer **and** at least as cheap, never
because it is new.

## 0. Before writing code: read the project

1. Kotlin version, `languageVersion` / `apiVersion`, `-X` flags and opt-ins from
   `gradle/libs.versions.toml` and the build files. JVM target, Android `minSdk`, KMP targets.
2. Open [references/modern-kotlin.md](references/modern-kotlin.md): use every **stable** feature of
   that version where it fits; experimental ones only if the project already enables them.
3. If the project is newer than `verified-against`, read
   [Kotlin what's new](https://kotlinlang.org/docs/whatsnew.html) for the missing versions first.
4. Follow existing project helpers (`fastForEach`, pooled builders, a `Result` type) instead of
   adding new ones.

## 1. No intermediate collections

Every `map`, `filter`, `associate`, `groupBy`, `sortedBy`, `toList`, `zip`, `flatMap` allocates a
new collection. Chains on hot paths (Flow transforms, Compose `remember`, rendering, parsing,
request handling) waste memory.

```kotlin
// Not this: a list of pairs, then a map
val names = categories.filter { it.active }.map { it.id to it.name }.toMap()

// This: one pass, one pre-sized map, no Pair
val names = HashMap<String, String>(categories.size)
for (category in categories) if (category.active) names[category.id] = category.name
```

- Single result, no collection: `count { }`, `any { }`, `none { }`, `all { }`, `sumOf { }`,
  `maxOfOrNull { }`, `firstOrNull { }`, never `filter { }.size` / `.isNotEmpty()` / `.first()`.
- Into a destination: `mapTo(ArrayList(n))`, `filterTo`, `mapNotNullTo`, `associateTo`,
  `groupByTo`. One pass, one allocation, readable.
- Grouping in order: `LinkedHashMap<K, MutableList<V>>()` + `getOrPut(key) { ArrayList() }.add(x)`.
  Counting: `groupingBy { }.eachCount()`.
- Lookups inside a loop: build a `HashMap` / `HashSet` once. `list.firstOrNull { }` per element is
  quadratic.
- Text: `buildString(capacity) { append(...) }`, not `joinToString` over a list built only for it.
- `asSequence()` only for long chains on large inputs or early termination; for two or three steps
  on a small list a loop is faster than a sequence.
- Return the read-only type of the builder you filled. No defensive `toList()` / `toMap()` copies.
- Chains stay acceptable on cold paths (tests, setup, one-off config) when clearly more readable.

Details, numbers and patterns: [references/allocations.md](references/allocations.md).

## 2. Pre-size and reuse

- `ArrayList(n)`, `HashMap(n)` (sized by expected entries), `StringBuilder(n)`, `buildList(n) { }`,
  `buildMap(n) { }`, `buildString(n) { }`.
- Primitive arrays (`IntArray`, `LongArray`, `FloatArray`) instead of `List<Int>` on hot paths: no
  boxing.
- `Enum.entries` (1.9+) instead of `values()`: `values()` copies the array on every call.
- `Regex`, formatters, `Json { }` instances, comparators: created once (`private val` at top
  level or in a companion), never per call.
- Constants: `const val` for primitives and strings.

## 3. No useless allocation in the language itself

- Lambdas passed to non-inline functions allocate when they capture. Higher-order helpers on hot
  paths are `inline`; use `crossinline` / `noinline` only when needed.
- `Pair` / `Triple` on hot paths allocate and box primitives: use a small `data class`, a
  `value class`, or two variables.
- `@JvmInline value class` wraps a single value without allocation (ids, units, money) when used
  as non-null and non-generic.
- `by lazy { }` allocates a lock and a holder; for single-threaded owners use
  `lazy(LazyThreadSafetyMode.NONE)`, or a plain `val` if it is cheap to compute eagerly.
- `object` / `data object` for stateless singletons and sealed leaves.
- Indexed loops on `RandomAccess` lists in very hot code avoid the iterator
  (`for (i in list.indices)`); in Compose code use `fastForEach` / `fastMap` from
  `androidx.compose.ui.util` where the project already depends on it.
- String templates over `+` chains and over `String.format`.
- Nullable primitives (`Int?`) box. Prefer a sentinel or a non-null default when the domain allows.

## 4. No useless code

- No dead code, commented-out code, unused parameters, unused imports, speculative abstractions,
  single-implementation interfaces created "for later", or wrappers that only forward.
- No defensive checks the type system already guarantees (`!!` after a smart cast, `?.` on a
  non-null, `else` on an exhaustive `when`).
- No redundant `distinctUntilChanged`, `toList()`, `withContext`, `remember`, `@Stable`: each must
  have a reason.
- The unused return value checker (Kotlin 2.3 experimental, on by default since 2.5) flags ignored
  results: fix the call, do not silence it. Mark a function `@IgnorableReturnValue` only when
  ignoring its result is legitimate.
- Prefer the shortest correct construct the version supports: `when` guards (2.2), non-local
  `break` / `continue` (2.2), `..<`, `data object`, smart casts instead of re-checks.

## 5. Measure before claiming

Do not claim a gain without evidence: `kotlinx-benchmark` / JMH, Jetpack Microbenchmark,
Macrobenchmark, allocation tracking in the profiler. A readable cold path beats a micro-optimized
one.

## 6. Checklist

- [ ] No chain of collection operators on a hot path; destinations pre-sized.
- [ ] No lookup by scan inside a loop.
- [ ] No `values()`, no per-call `Regex` / formatter, no boxing on hot paths.
- [ ] No capturing lambda or `Pair` allocated per item where an `inline` function or a loop does it.
- [ ] Every stable feature of the project's Kotlin version used where it simplifies, nothing
      experimental the project does not enable.
- [ ] No dead, redundant or speculative code; no ignored return values.
