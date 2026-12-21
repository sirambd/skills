# API availability by version

Use only what the project's versions provide. When the project is newer than this table, read
[CHANGES.md](https://github.com/Kotlin/kotlinx.coroutines/blob/master/CHANGES.md) for the missing
versions before writing code. When a project is older, do not suggest an upgrade inside an
unrelated change: write code that works on its version, and mention the upgrade once if it removes
real complexity.

## kotlinx.coroutines

| Version | Kotlin it is built with | What matters |
|---|---|---|
| 1.6 | 1.6 | New test API (`runTest`, `TestDispatcher`, `TestScope`); `limitedParallelism` (experimental); `Dispatchers.setMain` |
| 1.7 | 1.8 | `Dispatchers.IO` on Native; test API stable; `runTest(timeout)` |
| 1.8 | 1.9.21 | Wasm/JS target; `Main != Main.immediate` on Android; `runTest` default timeout 60 s |
| 1.9 | 2.0 | `limitedParallelism` stable, with optional name; `Flow.chunked` (experimental); `resume(value) { cause, value, ctx -> }` stable |
| 1.10 | 2.1 | `Flow.any`, `Flow.all`, `Flow.none` |
| 1.11 | 2.2.20 | `CompletableDeferred.asDeferred`; `SharedFlow.asFlow`; `ReceiveChannel.consumeTo`; terminal Flow-to-Map operators; `StateFlow.onSubscription` returning `StateFlow`; `Promise` APIs moved to the `web` source set; dispatcher as context key deprecated (use `ContinuationInterceptor`); lint against passing a `Job` to builders |
| 1.12 (rc) | 2.3.21 | `nonCancellable` replaces `NonCancellable`; cancelling `await` overloads renamed `consume`; API annotated for the unused return value checker; faster `flow` emission |

## Kotlin language features that change coroutine code

| Kotlin | Feature | Effect here |
|---|---|---|
| 1.7 | Definitely non-null types `T & Any` | generic flow helpers without `!!` |
| 1.9 | `data object` | sealed UI states / events with readable `toString` and no data |
| 2.0 | K2: smarter smart casts (locals, `||`, inline lambdas) | fewer `!!` / re-reads of `state.value` |
| 2.2 | Guard conditions in `when` (`is Loaded if x.items.isEmpty() ->`) | flatter state reducers |
| 2.2 | Non-local `break` / `continue` in inline lambdas | loops with `forEach`-like inline helpers |
| 2.3 | Explicit backing fields (experimental) | `val state: StateFlow<S> field = MutableStateFlow(...)` |
| 2.3 | Data-flow exhaustiveness for `when` | no dead `else` branches on sealed states |
| 2.4 | Context parameters stable; explicit backing fields stable | inject `CoroutineScope` / loggers as `context(scope: CoroutineScope)` where the project already uses them |
| 2.5 | Unused return value checker on by default (`check`) | an ignored `Job` / `Deferred` / `Flow` is reported; do not silence it, fix the call |

Experimental compiler features (`-X...`) are used only if the project already enables them.
