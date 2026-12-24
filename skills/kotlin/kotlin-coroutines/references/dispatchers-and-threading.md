# Dispatchers and threading

## Which dispatcher

| Work | Dispatcher |
|---|---|
| UI updates | `Dispatchers.Main.immediate` (default of `viewModelScope` / `lifecycleScope`) |
| Suspending network / DB APIs (Ktor, Room suspend, Retrofit suspend, SQLDelight coroutines, Supabase) | none: call them directly |
| Blocking I/O (files, JDBC, `InputStream`, legacy SDK) | `withContext(io)` |
| CPU-heavy work (parsing a large payload, image work, big sorts) | `withContext(Dispatchers.Default)`, when measured as material |
| Serial access to a non-thread-safe resource | `dispatcher.limitedParallelism(1)` |
| Bounded concurrency | `limitedParallelism(n)` or `Semaphore(n)` |

- `Dispatchers.Unconfined` is not used in production code.
- Nested `withContext` on the dispatcher already in use is redundant: remove it.
- Do not create thread pools (`newFixedThreadPoolContext`, `Executors...asCoroutineDispatcher()`)
  when a `limitedParallelism` view of `Dispatchers.IO` / `Default` does the job. Views share the
  underlying threads; separate pools do not and must be closed.
- `limitedParallelism(n, name)` takes a debug name since 1.9.

## Injection

Inject only the dispatchers a class really switches to, so tests can replace them:

```kotlin
class FileCache(
    private val io: CoroutineDispatcher = Dispatchers.IO,
) {
    suspend fun read(key: String): ByteArray? = withContext(io) { file(key).takeIf { it.exists() }?.readBytes() }
}
```

- A class that never calls `withContext` takes no dispatcher.
- Do not add a project-wide `DispatcherProvider` if the project does not have one; if it does, use it.

## KMP

- `Dispatchers.IO` exists on JVM, Android and Native (since 1.7; in `commonMain` it needs
  `import kotlinx.coroutines.IO`). It does **not** exist on JS / Wasm. If those targets are declared,
  inject the dispatcher, or provide it with `expect`/`actual`.
- `Dispatchers.Main` on iOS is the main queue; on Desktop it needs `kotlinx-coroutines-swing` (or
  JavaFX); on JVM tests it needs `setMain`.

## Shared mutable state

- Never mutate an `ArrayList`, `HashMap` or `var` from several coroutines on a multi-threaded
  dispatcher. Options, cheapest first:
  1. Do not share: each coroutine returns its result, the parent combines (`awaitAll`).
  2. `MutableStateFlow.update { }` for state (atomic compare-and-set loop).
  3. Atomics: `kotlin.concurrent.atomics` (Kotlin 2.1.20+, experimental: opt-in) or
     `kotlinx.atomicfu`, or `java.util.concurrent.atomic` on JVM-only code.
  4. `Mutex.withLock { }` when the critical section suspends or touches several values.
  5. `limitedParallelism(1)` to confine a whole component to one logical thread.
- `synchronized` / `ReentrantLock` must never surround a suspension point: the coroutine may resume
  on another thread, and the lock blocks a thread for the whole wait. For short non-suspending
  sections on JVM they remain acceptable.
- `Mutex` is not reentrant: calling `withLock` again from inside the same lock deadlocks.

## Main-safety check

A suspend function is main-safe when calling it from `Dispatchers.Main` never blocks the frame. Grep
for blocking calls inside suspend functions: `Thread.sleep`, `.get()` on futures, `readText`,
`readBytes`, `execute()` (OkHttp, JDBC), `runBlocking`, `blockingGet`.
