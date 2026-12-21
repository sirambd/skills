# Performance of coroutine code

A coroutine is cheap, not free: each `launch` / `async` allocates a job, a continuation per
suspension point and the lambda. Each `withContext` to another dispatcher costs two dispatches.
Each `Flow` operator adds a collector object.

## Rules

- Do not launch one coroutine per item for work that is a loop. One coroutine iterating is cheaper
  and keeps order; parallelize only when items wait on I/O, and bound it:

  ```kotlin
  suspend fun uploadAll(files: List<File>) = coroutineScope {
      val parallel = Semaphore(4)
      for (file in files) launch { parallel.withPermit { upload(file) } }
  }
  ```

- Do not wrap already-suspending calls in `withContext(Dispatchers.IO)`: two context switches for
  nothing.
- Batch context switches: one `withContext(io) { readA(); readB() }` rather than one per call.
- Share an expensive upstream once (`stateIn` / `shareIn` in an owned scope) instead of collecting
  the same cold flow from several places.
- Collect per screen, not per row. Many small flows collected per list item multiply subscriptions
  and invalidations.
- Re-query only when the input changed: `map { it.key }.distinctUntilChanged().flatMapLatest { }`.
- Coalesce invalidation-style events (`conflate()`, `debounce`, `sample`) when intermediate values do
  not matter; keep every event when they do.
- Combine several state sources with one `combine`, not with nested `flatMapLatest` chains.
- `flow { }` is lighter than `channelFlow { }`: use the channel builder only for concurrent emission.
- `StateFlow` comparisons use `equals`: data classes with big lists compare element by element on
  every update. Keep state small or pre-compute keys.
- Prefer eliminating duplicate work over adding parallelism.

## Measuring

- Do not claim a performance gain without a measurement: a benchmark (`kotlinx-benchmark`, Jetpack
  Macrobenchmark), a trace (Perfetto, Android Studio profiler) or allocation counts.
- `kotlinx-coroutines-debug` (`DebugProbes`) lists live coroutines to find leaks in tests.

For non-coroutine allocation rules (collections, boxing, lambdas), follow the `kotlin-optimization`
skill.
