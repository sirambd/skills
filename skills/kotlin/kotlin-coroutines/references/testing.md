# Testing coroutines

Library: `org.jetbrains.kotlinx:kotlinx-coroutines-test` (same version as core). Add Turbine
(`app.cash.turbine`) only if the project already uses it or flow assertions need it.

## Basics

```kotlin
@Test
fun `refresh publishes items`() = runTest {
    val repository = FakeRepository()
    val viewModel = ItemsViewModel(repository, io = StandardTestDispatcher(testScheduler))

    viewModel.refresh()
    advanceUntilIdle()

    assertEquals(listOf(item), viewModel.state.value.items)
}
```

- `runTest` skips `delay` with virtual time. Real `delay` / `Thread.sleep` in tests is forbidden.
- Injected dispatchers are replaced with a `TestDispatcher` sharing the test's `testScheduler`.
  A dispatcher with its own scheduler runs outside virtual time.
- `StandardTestDispatcher`: queued, deterministic, needs `runCurrent()` / `advanceTimeBy()` /
  `advanceUntilIdle()`. `UnconfinedTestDispatcher`: runs eagerly, handy for collectors and `setMain`.
- `runTest` default timeout is 60 s (1.8+), configurable with `runTest(timeout = ...)`.

## Dispatchers.Main

```kotlin
@BeforeTest fun setUp() = Dispatchers.setMain(UnconfinedTestDispatcher())
@AfterTest fun tearDown() = Dispatchers.resetMain()
```

Or a JUnit4 rule / JUnit5 extension doing the same. Without it, `viewModelScope` fails on JVM.
In `commonTest` use `kotlin.test` annotations (`@BeforeTest`, `@AfterTest`).

## Collecting flows in tests

```kotlin
@Test
fun `state follows filter`() = runTest {
    val viewModel = ItemsViewModel(FakeRepository())
    val states = mutableListOf<ItemsState>()
    backgroundScope.launch(UnconfinedTestDispatcher(testScheduler)) { viewModel.state.toList(states) }

    viewModel.setFilter("a")

    assertEquals(ItemsState.Ready(listOf(itemA)), states.last())
}
```

- Infinite collectors run in `backgroundScope`: cancelled automatically at the end of the test.
- With Turbine: `flow.test { assertEquals(x, awaitItem()); cancelAndIgnoreRemainingEvents() }`.
- `stateIn(WhileSubscribed)` only runs while collected: start a collector before asserting
  `state.value`.

## What to test

- Delayed first emission, real empty emission, non-empty emission.
- Cancellation: cancelling the caller stops the work and runs cleanup.
- Errors: a failure reaches the state and does not crash the scope.
- Timeouts with `advanceTimeBy`, retries with virtual backoff.
- Concurrency: two quick calls (double tap, concurrent refresh) do not run the work twice.

Fire-and-forget work launched into an injected scope is testable only if the test controls that
scope: inject `backgroundScope` or a `TestScope`.
