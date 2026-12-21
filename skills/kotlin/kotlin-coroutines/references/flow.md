# Flow

## Cold, hot, and who owns them

- Repositories and data sources expose **cold** `Flow` (Room / SQLDelight queries, `flow { }`,
  `callbackFlow`). They do not call `stateIn` / `shareIn` unless they receive a long-lived scope.
- A ViewModel turns them into **one** `StateFlow` per screen:

  ```kotlin
  val state: StateFlow<ScreenState> = combine(repository.items(), filter) { items, f -> reduce(items, f) }
      .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), ScreenState.Pending)
  ```

  `WhileSubscribed(5_000)` keeps the upstream alive across a configuration change and stops it when
  the UI is gone. `Eagerly` / `Lazily` keep it alive for the whole scope: only for state that must
  stay warm.
- `stateIn` / `shareIn` are called once, in a property initializer, never in a function called per
  collection (each call starts a new upstream).
- Mutable flows are private: `private val _state = MutableStateFlow(...)`,
  `val state: StateFlow<...> = _state.asStateFlow()`. With Kotlin 2.3+ explicit backing fields
  (experimental, `-Xexplicit-backing-fields`; stable in 2.4) remove the pair:

  ```kotlin
  val state: StateFlow<ScreenState>
      field = MutableStateFlow(ScreenState.Pending)
  ```

  Use them only if the project's Kotlin version supports them without extra flags, or already
  enables the flag.
- `SharedFlow.asFlow()` (1.11+) hides hot semantics behind a plain `Flow` view.

## State updates

- `_state.update { it.copy(...) }`, never `_state.value = _state.value.copy(...)` from several
  coroutines (lost updates).
- `StateFlow` already drops equal consecutive values: `distinctUntilChanged()` after a `StateFlow`
  is redundant.
- Use `distinctUntilChanged()` / `distinctUntilChangedBy { }` only before expensive downstream work,
  e.g. `map { it.ids }.distinctUntilChanged().flatMapLatest { ids -> load(ids) }`.

## Initial value

A database flow is asynchronous. When the UI distinguishes "not loaded yet" from "empty", the
initial value is a distinct pending state (`null`, `Pending`), never `emptyList()`. Show the empty
state only after a real empty emission.

## Choosing operators

| Need | Operator |
|---|---|
| Latest input wins, cancel stale work | `mapLatest`, `flatMapLatest`, `collectLatest` |
| Process every item in order | `map`, `flatMapConcat`, `collect` |
| Concurrent inner flows, bounded | `flatMapMerge(concurrency = n)` |
| Combine latest of several sources | `combine` |
| Pair items one by one | `zip` |
| Side effect without changing values | `onEach` (never side effects in `map`) |
| Only the latest value matters to a slow collector | `conflate()` |
| Producer and collector run in parallel, bounded | `buffer(capacity, onBufferOverflow)` |
| Time-based coalescing | `debounce`, `sample` (`@FlowPreview` on older versions) |
| Groups of N | `chunked(n)` (1.9+, experimental) |
| Short-circuit tests | `any` / `all` / `none` (1.10+) |
| Into a map | terminal map operators (1.11+) |

- `flowOn(dispatcher)` changes the upstream context only; it is the way to move blocking work in
  `flow { }` off the collector's thread. Never `withContext` around `emit`.
- `flow { }` cannot emit from another coroutine. Use `channelFlow { }` for concurrent emission and
  `callbackFlow { }` for listener APIs (see [channels-and-interop.md](channels-and-interop.md)).

## Errors

- `catch { }` handles upstream errors only. Place it after the operators it protects and before
  `stateIn` / `launchIn` / `collect`.
- A `launchIn(scope)` or `collect` without `catch` (or a `try` around `collect`) lets one failure
  cancel the collecting scope.
- `retry` / `retryWhen` with a bound and a backoff (`delay`) for transient errors only; never retry
  on cancellation or on authentication failures.
- Model recoverable errors as values in the state (`Loaded`, `Failed(reason)`), not as a crashed
  flow.

## One-off events

1. Preferred: model the effect as state (`pendingNavigation: Target?`) consumed by the UI, which
   calls back `onNavigationHandled()`. Survives recreation, never replays twice.
2. A single collector that must not miss events: `Channel<Event>(Channel.BUFFERED)` exposed with
   `receiveAsFlow()`. Collected with `Dispatchers.Main.immediate` to avoid losing an event between
   lifecycle stop and start.
3. `SharedFlow(replay = 0)` drops events emitted while nobody collects: only for broadcast where
   missing an event is acceptable.

## SharedFlow configuration

`MutableSharedFlow(replay, extraBufferCapacity, onBufferOverflow)` is always configured on purpose:

- `replay`: how many past values a new collector receives.
- `extraBufferCapacity` + `onBufferOverflow = DROP_OLDEST` lets `tryEmit` succeed from non-suspending
  code without suspending emitters.
- `onBufferOverflow = SUSPEND` (default) applies backpressure to emitters.

## Collection in UI

Collect once per screen, lifecycle-aware (`collectAsStateWithLifecycle`,
`repeatOnLifecycle(STARTED)`), never per list item. See [platforms.md](platforms.md).
