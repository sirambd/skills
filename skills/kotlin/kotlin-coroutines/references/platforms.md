# Platforms

## Android

- Views: collect in `lifecycleScope.launch { repeatOnLifecycle(Lifecycle.State.STARTED) { flow.collect { } } }`
  or `flow.flowWithLifecycle(lifecycle)`. A bare `lifecycleScope.launch { flow.collect { } }` keeps
  collecting in the background.
- `viewModelScope` runs on `Dispatchers.Main.immediate`. Long CPU work moves to `Default`.
- Work that must survive process death goes to WorkManager (`CoroutineWorker`), not to an app scope.
- `Dispatchers.Main` and `Main.immediate` are different since 1.8; `immediate` avoids a re-dispatch
  when already on the main thread.

## Jetpack Compose and Compose Multiplatform

- Collect with `collectAsStateWithLifecycle()` (`androidx.lifecycle:lifecycle-runtime-compose`, or
  `org.jetbrains.androidx.lifecycle:lifecycle-runtime-compose` in KMP). `collectAsState()` keeps
  collecting while the app is in background.
- Collect once in the screen's route, pass values or `() -> T` providers down. Never collect a flow
  per lazy item.
- `LaunchedEffect(key)` for work tied to composition and its keys; changing the key cancels and
  restarts it. `rememberCoroutineScope()` for work launched by a user event (click), never to start
  work during composition.
- No side effect in a composable body: no `launch`, no `flow.collect`, no repository call.
- `snapshotFlow { state.value }` turns Compose state into a `Flow` inside an effect.
- `produceState` for a value produced by a suspending source local to a composable.

## Kotlin Multiplatform

- `commonMain` uses only APIs present on all targets: no `runBlocking` (absent on JS / Wasm),
  no `Dispatchers.IO` if JS / Wasm targets exist, no `java.*`.
- ViewModels: `androidx.lifecycle.ViewModel` is multiplatform; prefer it to a hand-made presenter
  scope. A hand-made scope (`MainScope()`) is cancelled by its owner.
- Atomics in common code: `kotlin.concurrent.atomics` (Kotlin 2.1.20+, opt-in) or `atomicfu`.

## iOS / Swift interop

- Suspend functions are exported to Swift as `async` (Swift 5.5+) or completion handlers; Swift
  `Task` cancellation does **not** cancel the Kotlin coroutine without a bridge.
- `Flow` is not usable from Swift as-is. Use what the project already has: SKIE,
  KMP-NativeCoroutines, Swift export (Kotlin 2.5: beta), or a small wrapper that exposes
  `collect(onEach:onCompletion:) -> Cancellable` and cancels a Kotlin `Job`.
- Collect on the main actor for UI; switch to `Dispatchers.Main` in Kotlin before calling UIKit /
  SwiftUI callbacks.

## Backend (JVM)

- Blocking drivers (JDBC, JPA) run on `Dispatchers.IO` or a `limitedParallelism` view sized to the
  connection pool; prefer R2DBC / async drivers when the project uses them.
- Propagate context with `ThreadContextElement`: `MDCContext()` (`kotlinx-coroutines-slf4j`) for
  logging, the framework's element for tracing / security.
- Request handlers already run in a coroutine (Ktor, Spring WebFlux `suspend`): no `runBlocking`,
  no `GlobalScope`.
