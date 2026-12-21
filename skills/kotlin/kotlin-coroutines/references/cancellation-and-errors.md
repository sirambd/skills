# Cancellation and errors

## Rethrow cancellation, always

```kotlin
try {
    repository.synchronize()
} catch (cancelled: CancellationException) {
    throw cancelled
} catch (error: Exception) {
    report(error)
}
```

- `runCatching { }` around suspend code is forbidden: it captures `CancellationException`, so a
  cancelled coroutine keeps running as if it had failed. When a `Result` is really wanted, use one
  shared helper per project:

  ```kotlin
  inline fun <T> runCatchingCancellable(block: () -> T): Result<T> =
      try {
          Result.success(block())
      } catch (cancelled: CancellationException) {
          throw cancelled
      } catch (error: Throwable) {
          Result.failure(error)
      }
  ```

  It is `inline`, so it works with suspend calls inside `block` and allocates no lambda.
- A catch on a specific type (`catch (e: IOException)`) needs no extra branch: it cannot catch
  cancellation.
- Domain errors are ordinary exceptions or sealed results, never subclasses of
  `CancellationException`.
- Cancellation is never turned into a retry.

## Cooperative cancellation

- A loop that does not suspend calls `ensureActive()` (or `yield()` when it should also let other
  coroutines run) at a reasonable granularity, not on every tiny element.
- Polling: `while (true) { work(); delay(period) }` is fine, `delay` is cancellable. A busy loop
  without a suspension point is not.
- Blocking calls are not cancellable. Use the interruptible variant when one exists
  (`runInterruptible(io) { blockingCall() }` on JVM), or close the resource from
  `invokeOnCancellation`.

## Cleanup

```kotlin
val lock = acquire()
try {
    use(lock)
} finally {
    withContext(NonCancellable) { lock.releaseRemotely() } // suspend call in finally
}
```

- `finally` only releases or resets state. A suspend call there needs `withContext(NonCancellable)`,
  otherwise it throws immediately in a cancelled coroutine.
- kotlinx.coroutines 1.12 introduces `nonCancellable` as the structured replacement of
  `NonCancellable`: use it once the project is on 1.12+, follow its deprecation message.
- Resources opened inside `withTimeout` are closed in `finally` (or `use { }`): the timeout can fire
  between opening and returning.

## Timeouts

- `withTimeoutOrNull(d) { }` when a fallback exists. It returns `null` and does not throw.
- `withTimeout` throws `TimeoutCancellationException`, a `CancellationException`. Uncaught inside a
  `launch`, it cancels that coroutine silently. Catch it **before** the generic cancellation branch
  when it needs its own handling:

  ```kotlin
  try {
      withTimeout(5.seconds) { api.fetch() }
  } catch (timeout: TimeoutCancellationException) {
      showTimeout()
  }
  ```

- Use `kotlin.time.Duration` (`5.seconds`), not raw milliseconds.

## Where exceptions go

- `launch`: an uncaught exception cancels the parent and reaches the root
  `CoroutineExceptionHandler` (or the platform's uncaught handler). Install a handler only on root
  scopes (app scope), for logging; it does not recover anything.
- `async`: the exception is stored in the `Deferred` and thrown by `await()`. It **also** cancels the
  parent scope when the `async` is a child of `coroutineScope`. Every `Deferred` is awaited.
- `try { deferred.await() } catch` inside the same `coroutineScope` as the failing child does not
  contain the failure: the scope is already cancelled. Catch around the whole `coroutineScope`,
  inside the child, or use `supervisorScope`.
- Flow: errors go downstream; see [flow.md](flow.md).

## Partial failures

Sequential calls that may fail independently (one request per item) run in a loop that counts
failures and reports them. They never stop silently at the first error, and never swallow them.
