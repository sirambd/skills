---
name: offline-first-sync
description: "Local-first data layer rules for Android and KMP apps: local database (Room, SQLDelight) as the observable source of truth, remote fetch and realtime reconciliation, pending first emission versus empty, distinct offline / auth / backend error states, foreground resume and session restore, account switches. Use when building or reviewing repositories, sync managers, realtime listeners, lifecycle refresh or loading/empty/error UI states."
license: Apache-2.0
metadata:
  author: sirambd
  version: "1.0.0"
  last-updated: "2026-12-21"
  complements: "https://github.com/android/skills"
  keywords: [android, kmp, offline-first, room, sqldelight, sync, realtime, auth, flow]
---

# Offline-first sync

Complements Google's Android skills ([github.com/android/skills](https://github.com/android/skills))
and the `kotlin-coroutines` skill: coroutine mechanics come from there, this skill gives the data
architecture.

## 1. Architecture contract

```text
Remote fetch / realtime -> Repository -> local DB -> Flow -> ViewModel -> UI
```

- The local database is the **only** observable source of truth. The UI never renders a network
  response or a realtime payload directly.
- Remote fetch and realtime events **reconcile** the database: upsert, delete, mark stale.
  Mutations triggered by realtime are idempotent.
- Repositories expose cold `Flow`s from DAO / queries, and `suspend` functions for commands
  (`refresh()`, `submit()`).
- Writes the user makes offline are queued locally (outbox table or WorkManager) and replayed in
  order; the UI shows them from the database immediately.

## 2. First emission is not "empty"

- A database `Flow<List<T>>` is asynchronous. Its initial UI value is a distinct **pending** state
  (`null`, `Pending`), never `emptyList()`.
- While pending, render nothing in the data region (or a skeleton if the project uses them): no
  empty placeholder, no flash of "No items".
- Show Empty only after the database emitted an actual empty list.
- Remote sync status is an **independent** state: data may be shown while the server is
  unreachable, and a failed sync is not proof that the remote dataset is empty.

```kotlin
sealed interface ListState<out T> {
    data object Pending : ListState<Nothing>
    data class Ready<T>(val items: List<T>) : ListState<T>
}
data class ScreenState(val list: ListState<Order>, val sync: SyncStatus)
```

## 3. Errors are different states

Keep separate states, and never show one as another:

| State | Source | UI |
|---|---|---|
| Offline | platform connectivity | offline banner, cached data stays |
| Session / auth | 401, refresh failure confirmed, revoked membership | sign-in prompt or session banner |
| Backend / RPC | 4xx validation, 5xx, timeouts | contextual error, retry |
| Realtime degraded | subscription error | silent retry; optional discreet indicator |

- "Network available" does not mean "request succeeded": connectivity says nothing about auth,
  permissions or server health.
- Retry canonical refresh when a validated network returns or changes (Wi-Fi <-> cellular), and with
  backoff for transient server errors. Retries are cancellable and scoped to the current account.
- A single invalid queued item (bad cursor, rejected write) is reconciled per item; it never blocks
  the whole sync and is never swallowed.

## 4. Foreground resume and session

- On Android `onStart` (process-lifecycle `ON_START`) and iOS `scenePhase == .active`: first await
  restoration of the persisted session (including a pending token refresh), **then** run the
  canonical sync.
- Serialize foreground recovery with a `Mutex`: a concurrent network event, lifecycle callback or
  manual retry joins the running recovery instead of starting a second token refresh.
- A transient failure (initializing, refresh failed because offline, membership fetch failed) is not
  a sign-out. Keep the account, its selections and its cache. Clear them only on explicit sign-out,
  confirmed unauthenticated state, or revoked membership.
- Suppress "session expired" banners while recovery is in progress; clear them after a successful
  sync; show them only after a definitive auth failure.

## 5. Account and identity changes

- All caches, selections and queued work are **scoped to an account**. On account switch or
  sign-out, cancel in-flight work for the old account and clear its UI state.
- Before writing a remote result to the database, check that the active identity still matches the
  one that started the request: an old account's response must never fill the next account's cache.

## 6. Realtime bridge

- `callbackFlow` with exactly one subscription per scope, unsubscribed in `awaitClose`.
- Bounded buffering; coalesce invalidation-style events, keep ordered domain events.
- After reconnect, run a fresh canonical fetch **before** trusting new realtime events: most realtime
  services (Postgres changes, Firestore listeners without persistence, websockets) do not replay the
  offline window.
- Never one coroutine per incoming event without a concurrency bound; batch database writes.

## 7. Selection and navigation state

- Different selections (selected item, selected conversation, selected tab) are separate UI states;
  never infer one from another.
- Preserve selections across top-level tab switches; reset them only on explicit dismiss/back or on
  account change.
- Opening an item for real (user action) triggers side effects such as "mark as read"; an automatic
  selection during initial collection does not.

## 8. Tests to write

- Delayed first emission, genuine empty emission, non-empty emission.
- Offline start with cache; offline then online (reconcile); server error then successful retry.
- Background -> foreground with valid, expired-but-refreshable, offline and revoked sessions.
- Concurrent resume and network events start a single recovery.
- Account switch during an in-flight request does not leak data into the new account.
- Assertions use virtual time (`runTest`), never arbitrary real delays.
