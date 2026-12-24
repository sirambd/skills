---
name: kotlin-coroutines
description: "Write, review and fix Kotlin coroutines and Flow code in any Kotlin, Android or KMP project. Use for scopes, launch/async, suspend APIs, cancellation, exceptions, dispatchers, Flow/StateFlow/SharedFlow, channels, callback bridges, Compose/lifecycle collection and coroutine tests. Adapts to the project's Kotlin and kotlinx.coroutines versions. Not for build setup or non-concurrent Kotlin style (see kotlin-optimization)."
license: Apache-2.0
metadata:
  author: sirambd
  version: "1.0.0"
  last-updated: "2026-12-21"
  verified-against: "Kotlin 2.5.0, kotlinx.coroutines 1.11.0 (1.12.0-rc01 noted)"
  keywords: [kotlin, coroutines, flow, structured-concurrency, cancellation, kmp, android, testing]
---

# Kotlin coroutines

The rule behind every section: **every coroutine has an owner, every failure has a path, and
cancellation always wins.** No coroutine, buffer, dispatcher switch or operator that the code does
not need.

## 0. Before writing code: read the project

1. Versions. Read `gradle/libs.versions.toml`, then `build.gradle(.kts)` / `settings.gradle(.kts)`:
   Kotlin version, `kotlinx-coroutines-*` version, `languageVersion` / `apiVersion`, opt-ins
   (`-opt-in=...`, `optIn(...)`) and `-X` compiler flags.
2. Targets. JVM only, Android, or KMP (`commonMain`, `iosMain`, `jsMain`, `wasmJsMain`...).
   An API used in `commonMain` must exist on **every** declared target.
3. Existing conventions: injected `CoroutineScope` / dispatchers, a `DispatcherProvider`, an
   application scope, error wrapper types, test helpers. Follow them instead of adding new ones.
4. Open [references/versions.md](references/versions.md) and only use APIs available in the
   project's versions. A `@ExperimentalCoroutinesApi` / `@FlowPreview` API is used only if the
   project already opts in, or with a local `@OptIn` and a one-line reason.
5. If the project is newer than this skill's `verified-against`, read the official
   [kotlinx.coroutines CHANGES.md](https://github.com/Kotlin/kotlinx.coroutines/blob/master/CHANGES.md)
   and [Kotlin what's new](https://kotlinlang.org/docs/whatsnew.html) for the gap: they win over
   this skill. Never invent an API.

## 1. Hard rules (never break)

1. **No hard-coded `GlobalScope`** in a class, no ad-hoc `CoroutineScope(Dispatchers.X)` in a class.
   Work is owned by a suspending caller, a framework scope (`viewModelScope`, `lifecycleScope`,
   `rememberCoroutineScope`, `LaunchedEffect`), or an **injected** scope with a documented lifetime.
   `GlobalScope` (`@DelicateCoroutinesApi`) is legitimate only for a top-level process that lives as
   long as the application, or as the default value of an injected external scope; see
   [structured-concurrency.md](references/structured-concurrency.md#globalscope-the-legitimate-cases).
2. **Suspend functions do not leak work**: children run inside `coroutineScope { }` /
   `supervisorScope { }`. Launching into an outside scope from a `suspend fun` is allowed only when
   the work must outlive the caller, and is then named and commented.
3. **`async` only when the result is awaited.** Otherwise `launch`. Never `async { }.await()` in a
   row: that is a plain call.
4. **Never pass `Job()` / `SupervisorJob()` to a builder** (`launch(SupervisorJob()) { }` breaks the
   parent link). Use `supervisorScope { }` or a scope created with `SupervisorJob()`.
5. **`CancellationException` is always rethrown.** No `runCatching { }` around suspend code, no
   `catch (e: Exception)` / `Throwable` without a rethrow branch first. Never use
   `CancellationException` for domain errors.
6. **No `runBlocking`** outside `main()` and legacy blocking entry points; never inside suspend code,
   never in `commonMain` (does not exist on JS/Wasm, deadlocks on a single-threaded caller).
7. **Main-safe suspend functions.** A suspend function never blocks its caller. Blocking APIs (file,
   JDBC, legacy SDK) go behind `withContext(io)`; **already-suspending APIs (Ktor, Room suspend DAO,
   Retrofit suspend, Supabase, SQLDelight coroutines) are not wrapped in `withContext` by reflex.**
8. **No unbounded buffering.** No `Channel(UNLIMITED)`, no `buffer(UNLIMITED)`, no one coroutine per
   event without a bound. Choose capacity and overflow deliberately.
9. **Hot flows are owned.** `stateIn` / `shareIn` only in a scope with a known lifetime (ViewModel,
   injected app scope). Mutable state is private; expose `StateFlow` / `SharedFlow` / `Flow`.
10. **Tests use virtual time** (`runTest`), never real `delay` or `Thread.sleep`.

## 2. Decision tables

| Need | Use |
|---|---|
| Parallel results, one failure fails all | `coroutineScope { a = async{}; b = async{}; f(a.await(), b.await()) }` |
| Independent children, failures isolated | `supervisorScope { }` + handle each child's error |
| Fire-and-forget from UI | `viewModelScope.launch { }` with a double-tap guard in state |
| Work that outlives the screen | injected application scope, documented |
| App-lifetime background process (metrics, heartbeat) | app scope at the composition root, or `GlobalScope` with opt-in + handler |
| Switch to blocking I/O | `withContext(ioDispatcher) { }` (injected) |
| CPU-heavy transform | `withContext(Dispatchers.Default)` when measured as material |
| Bound concurrency | `dispatcher.limitedParallelism(n)` (stable since 1.9) or `Semaphore(n)` |
| Mutual exclusion in suspend code | `Mutex.withLock { }` (never `synchronized` around a suspension point) |
| Timeout with fallback | `withTimeoutOrNull(d) { }` |
| Callback once -> suspend | `suspendCancellableCoroutine { cont -> ...; cont.invokeOnCancellation { } }` |
| Listener -> stream | `callbackFlow { ...; awaitClose { unregister() } }` |
| Screen state | `StateFlow` via `stateIn(scope, WhileSubscribed(5_000), initial)` |
| Broadcast events, many collectors | `SharedFlow` with explicit `replay` / `extraBufferCapacity` / `onBufferOverflow` |
| One-off effect, one collector | state field consumed by the UI, or `Channel(BUFFERED)` + `receiveAsFlow()` |
| Newer input makes old work useless | `mapLatest` / `flatMapLatest` / `collectLatest` |
| Every item must complete | `collect` / `flatMapConcat` |

## 3. Topic references (open the one you need)

| Topic | File |
|---|---|
| Scopes, builders, structured concurrency, app scope, KMP `MainScope` | [structured-concurrency.md](references/structured-concurrency.md) |
| Cancellation, exceptions, timeouts, `finally`, `CoroutineExceptionHandler` | [cancellation-and-errors.md](references/cancellation-and-errors.md) |
| Dispatchers, main-safety, injection, `Mutex`, atomics, shared state | [dispatchers-and-threading.md](references/dispatchers-and-threading.md) |
| Flow: cold/hot, operators, `stateIn`, events, backpressure, errors | [flow.md](references/flow.md) |
| Channels, `produce`, callback/Future/Rx/Promise interop | [channels-and-interop.md](references/channels-and-interop.md) |
| Android lifecycle, Compose effects, KMP, iOS/Swift, backend | [platforms.md](references/platforms.md) |
| `runTest`, `TestDispatcher`, `setMain`, Turbine, `backgroundScope` | [testing.md](references/testing.md) |
| Allocation and scheduling cost of coroutine code | [performance.md](references/performance.md) |
| API availability by Kotlin / kotlinx.coroutines version | [versions.md](references/versions.md) |

## 4. Review output

For a review or refactor, per finding, in this order and nothing more:

1. **Problem**: what is wrong and the concrete risk (leak, lost error, ANR, frozen UI, flaky test).
2. **Before**: the smallest snippet that shows it.
3. **After**: the corrected snippet, compiling against the project's versions.
4. **Why**: one or two sentences (ownership, cancellation path, thread, testability).

Several findings in the same code are fixed together in one "After". Conceptual questions skip
Before/After.

## 5. Checklist for every coroutine change

- [ ] Who owns this coroutine, and what cancels it?
- [ ] Is every `Deferred` awaited, every `Job` either joined or owned by a scope?
- [ ] Does every generic `catch` around suspend code rethrow `CancellationException` first?
- [ ] Can a slow collector grow memory without bound?
- [ ] Is blocking work off Main / Default, and nothing wrapped in `withContext` for no reason?
- [ ] Are hot flows created once, in an owned scope, with mutable state kept private?
- [ ] In `commonMain`: does every API exist on every target?
- [ ] Is it tested with `runTest` and injected dispatchers, without real delays?
