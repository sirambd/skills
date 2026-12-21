# Structured concurrency

## Who owns a coroutine

| Context | Owner |
|---|---|
| Inside a `suspend fun` | the caller: `coroutineScope { }` / `supervisorScope { }` |
| Android ViewModel / KMP `androidx.lifecycle.ViewModel` | `viewModelScope` |
| Activity / Fragment | `lifecycleScope` + `repeatOnLifecycle` |
| Composable, effect tied to composition | `LaunchedEffect(key)` |
| Composable, launched by a user event | `rememberCoroutineScope()` |
| Work that must outlive any screen (sync, upload) | injected application scope, or WorkManager on Android |
| Plain class with its own lifetime (presenter, service) | a scope it creates **and cancels** in `close()` / `dispose()` |

An application scope is created once, at the composition root:

```kotlin
// DI / composition root only
val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Default + CoroutineName("app"))
```

Classes receive it as a constructor parameter (`private val scope: CoroutineScope`). They never
build their own `CoroutineScope(...)` inline.

## Builders

```kotlin
// Parallel, all-or-nothing: one failure cancels the siblings and rethrows
suspend fun loadScreen(id: String): Screen = coroutineScope {
    val user = async { users.get(id) }
    val feed = async { feed.get(id) }
    Screen(user.await(), feed.await())
}

// Independent tasks: a failure stays local
suspend fun refreshAll(sources: List<Source>): Int = supervisorScope {
    sources.map { source -> async { runCatchingCancellable { source.refresh() } } }
        .awaitAll()
        .count { it.isFailure }
}
```

`runCatchingCancellable` is defined in [cancellation-and-errors.md](cancellation-and-errors.md).

- `coroutineScope` waits for **all** children. Ending a `suspend fun` with
  `coroutineScope { launch { work() } }` does not make `work()` background: the caller waits.
  If the work really must not be awaited, it belongs to an injected scope, documented.
- Sequential calls are plain calls. `val a = async { x() }.await()` is noise.
- `async` + immediate `await` for each element in a loop is sequential; start them all, then
  `awaitAll()`, and bound the parallelism when the list is large (see
  [dispatchers-and-threading.md](dispatchers-and-threading.md)).
- `launch(Job())`, `async(SupervisorJob())`, `withContext(Job())` detach the child from its parent:
  the parent no longer waits for it nor cancels it. Since kotlinx.coroutines 1.11 a lint flags it.

## Scope lifetime

- A cancelled scope is dead: every later `launch` is silently cancelled. To stop work and keep the
  scope, use `scope.coroutineContext.job.cancelChildren()`.
- `MainScope()` (KMP presenters, iOS wrappers) must be cancelled in the owner's `onCleared` /
  `deinit` / `close`.
- Name long-lived coroutines (`CoroutineName("orders-sync")`) for debugging; it costs one context
  element, so do not name every short call.

## Fire-and-forget guard

```kotlin
fun onSubmit() {
    if (state.value.submitting) return
    _state.update { it.copy(submitting = true) }
    viewModelScope.launch {
        try {
            repository.submit(state.value.form)
        } finally {
            _state.update { it.copy(submitting = false) }
        }
    }
}
```
