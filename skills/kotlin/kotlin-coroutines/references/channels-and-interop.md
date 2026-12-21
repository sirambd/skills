# Channels and interop

## Channels

- Prefer `produce { }` (closed automatically when the producer ends) over a manual `Channel` that
  someone must remember to `close()`.
- Capacity is a decision: `RENDEZVOUS` (default, handoff), `BUFFERED` (64 by default), `CONFLATED`
  (latest only), a fixed `n`, or `Channel(n, BufferOverflow.DROP_OLDEST)`. Never `UNLIMITED` for
  data coming from outside the process.
- Several consumers sharing work: each runs `for (item in channel)`. `consumeEach` cancels the
  channel when the consumer ends and must not be shared.
- `ReceiveChannel.consumeTo(collection)` (1.11+) drains a channel into a collection.
- A channel is a queue between coroutines. For state use `StateFlow`; for streams use `Flow`.

## One-shot callback -> suspend

```kotlin
suspend fun Client.fetch(id: String): Item = suspendCancellableCoroutine { cont ->
    val call = request(id,
        onSuccess = { item -> cont.resume(item) },
        onError = { error -> cont.resumeWithException(error) },
    )
    cont.invokeOnCancellation { call.cancel() }
}
```

- Always `suspendCancellableCoroutine`, never `suspendCoroutine` (not cancellable).
- Resume exactly once. If the API may call back twice, guard it (`if (cont.isActive)`).
- When a resumed value holds a resource, use the `resume(value) { cause, value, context -> close }`
  overload (stable since 1.9) so it is released if cancellation wins the race.

## Listener -> Flow

```kotlin
fun LocationClient.updates(): Flow<Location> = callbackFlow {
    val listener = Listener { location -> trySend(location) }
    register(listener)
    awaitClose { unregister(listener) }
}.conflate()
```

- `awaitClose { }` is mandatory: without it the flow completes immediately or leaks the listener.
- `trySend` from callbacks (never `runBlocking { send() }`). Choose what happens on a full buffer:
  `conflate()` / `buffer(n, DROP_OLDEST)` for samples, `buffer(n)` with suspension for events that
  all matter.
- Register exactly one subscription per collector; share it with `shareIn` in an owned scope if many
  collectors need it.
- `channelFlow` is for concurrent emission from several coroutines inside the builder;
  `callbackFlow` is the same builder that also enforces `awaitClose`.

## Other async types

| Source | Bridge |
|---|---|
| `CompletableFuture` / `ListenableFuture` | `.await()` (`kotlinx-coroutines-jdk8` merged in core, `-guava`); never `.get()` |
| Java `Future` (blocking only) | `runInterruptible(io) { future.get() }` |
| RxJava | `kotlinx-coroutines-rx3`: `await()`, `asFlow()`, `asObservable()` |
| JS `Promise` | `.await()`, `promise { }` (in the `web` source set since 1.11) |
| Reactive Streams | `kotlinx-coroutines-reactive` |
| Android `Task` (Play Services) | `kotlinx-coroutines-play-services`: `.await()` |

kotlinx.coroutines 1.12 renames the `await` overloads that cancel their source to `consume`:
follow the deprecation message when upgrading.
