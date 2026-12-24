---
name: compose-craft
description: "Structure and write Jetpack Compose and Compose Multiplatform UI so nothing recomposes, relayouts or redraws for no reason. Use for any new or modified composable, screen, design-system component or preview in an Android or KMP project: Screen plus private Content, one component per file with co-located previews, grouped design-system files, callbacks down, deferred state reads to the nearest scope that needs them. Complements Google's jetpack-compose-performance skill."
license: Apache-2.0
metadata:
  author: sirambd
  version: "1.0.0"
  last-updated: "2026-12-21"
  complements: "https://github.com/android/skills (jetpack-compose/jetpack-compose-performance, jetpack-compose/adaptive)"
  keywords: [compose, compose-multiplatform, recomposition, previews, design-system, architecture, performance]
---

# Compose craft

This skill is a **complement to Google's Android skills**, not a replacement:
[github.com/android/skills](https://github.com/android/skills). Install at least
`jetpack-compose-performance` and `adaptive` next to it (`npx skills add android/skills` or
`android skills add --all`). When they disagree on **structure**, this skill wins; on **measured
performance facts and platform behavior**, Google's skill wins.

The rule behind every section: **no useless recomposition, no useless phase.**

## 0. Before writing code: read the project

- Compose version (BOM or Compose Multiplatform plugin), Kotlin version, Compose compiler options
  (`composeCompiler { }`, stability configuration file). Strong skipping is on by default since
  Kotlin 2.0.20: unstable parameters no longer prevent skipping, lambdas are remembered by their
  captures.
- Android-only (`androidx.compose`) or Compose Multiplatform (`org.jetbrains.compose`). In
  `commonMain` use only multiplatform artifacts (`org.jetbrains.androidx.lifecycle`,
  `org.jetbrains.androidx.navigation`, Compose resources) and no `android.*`.
- The project's design-system module, naming prefix, theme and existing previews conventions.
  Follow them; the defaults below apply when the project has none.

## 1. Screen anatomy

Every screen has exactly two top-level composables in `XxxScreen.kt`:

```kotlin
@Composable
fun ArticleDetailScreen(articleId: String, onBack: () -> Unit, viewModel: ArticleDetailViewModel = viewModel(key = articleId) { ... }) {
    val state = viewModel.state.collectAsStateWithLifecycle()      // kept as State, no `by`
    val actions = viewModel.actions.collectAsStateWithLifecycle()
    ArticleDetailContent(
        state = { state.value },
        actionState = { actions.value },
        onPrimary = viewModel::onPrimary,                             // stable method reference
        onBack = onBack,
    )
}

@Composable
private fun ArticleDetailContent(
    state: () -> ArticleDetailState,
    actionState: () -> ActionState,
    onPrimary: (Action) -> Unit,
    onBack: () -> Unit,
) { /* Scaffold + parts */ }
```

- `XxxScreen` is the public entry point that navigation calls; no extra `XxxRoute` wrapper. The
  stateless part is `XxxContent`, so the two names never collide.
- The Screen is the only place that knows the ViewModel. It collects, then forwards **providers**
  and method references. It never reads a value only to forward it.
- `Content` is `private`, takes plain state or providers plus callbacks, and is what previews
  render. Previews never build a ViewModel, a repository or a database.
- Each screen owns its own `Scaffold` unless the project's navigation shell decides otherwise.

## 2. Cut the Content into small logical pieces

- `Content` only assembles: Scaffold, top bar, bottom bar, body. Each logical part (header, filter
  row, header, comment card, dialog, empty state) is its own composable.
- **One component per file, with its previews at the bottom of that same file** (light and dark at
  least; phone and tablet for screens). Private preview helpers and fixtures live there too. No
  standalone `*Preview.kt` / `*Previews.kt` files.
- Package layout, one `ui` package per screen:

  ```text
  feature/articles/detail/
      ArticleDetailScreen.kt     Screen + private Content + screen previews
      ArticleDetailViewModel.kt
      ArticleDetailState.kt      state classes, one concept per file
      components/
          ArticleHeader.kt       component + previews
          CategoryFilterRow.kt
          CommentCard.kt
  ```

- A screen's components stay `internal` to its feature. Do not move them to the design system
  because two screens look alike; only primitives are shared.

## 3. Design system: grouped, reusable, previewed

The design-system module holds only primitives every feature can use: buttons, cards, chips,
dialogs, badges, headers, empty states, inputs.

- Group by family in one file: `Buttons.kt`, `Chips.kt`, `Cards.kt`, `Dialogs.kt`, `Inputs.kt`.
  Each public component has its previews in that file.
- Names start with the project prefix (`AppButton`, `AcmeFilterChip`), so they never clash with
  Material.
- Parameters: required data first, `modifier: Modifier = Modifier` as the first optional one, then
  options with defaults. Slots (`@Composable () -> Unit`) only where content really varies.
- Icons and vectors are built once per process (cached `ImageVector`), never per row.
- Previews use deterministic fake data and never touch network, database or credentials.

## 4. State down, events up

- A child receives the smallest value it needs (`status: Status`, not the whole article) and reports
  intents through callbacks (`onSelect: (String?) -> Unit`).
- Never pass a ViewModel, a repository, a `Flow` or a `MutableState` to a child.
- In lazy items, build the per-item lambda from a stable callback: `onLike = { onLike(comment.id) }`.
- Hoist only what a parent must know. Local UI state (menu open, focus, text being typed) stays in
  the component that owns it, so it recomposes alone. Saveable UI state uses `rememberSaveable`.

## 5. Read state in the nearest scope that needs it

Writing `selected = selectedId == item.id` reads `selectedId` **in the scope that evaluates the
expression**. If that is the Screen, the Screen, the Content and everything between recompose on each
change. This applies to discrete state (filter, selection, tab) as much as to animation and scroll.

- Pass `() -> T` providers down; resolve them in the **nearest common parent** of the composables
  that need the value, then pass plain values below it. Example: `CategoryFilterRow(selectedId: () -> String?)`
  reads once and gives each chip `selected: Boolean`. A tap recomposes the row and the two chips
  that changed, not the Screen, the Scaffold or the grid.
- A leaf that needs the value **in composition** (text, icon shown or not) takes a plain value. A
  leaf that only needs it in layout or draw takes a provider and reads it there.
- Reading state in a `LazyColumn` / `LazyVerticalGrid` DSL block (before `item` calls) runs in the
  item provider: it rebuilds the item list without recomposing the host.
- Per-item selection in a lazy list:
  `val selected by remember(item.id) { derivedStateOf { selectedId() == item.id } }`. Only items
  whose result flips recompose.
- `derivedStateOf` only when the result changes less often than its inputs (a count, a "has error"
  flag, `firstVisibleItemIndex > 0`); never around a plain `list.size`.
- Review question for every parameter: "where is this value read, and does that scope need it?"

## 6. Skip phases

- Animated colour / alpha: `Modifier.drawBehind { drawRect(color()) }`, `graphicsLayer { alpha = a() }`.
- Offsets and scroll-driven motion: `Modifier.offset { IntOffset(...) }` (lambda version),
  `graphicsLayer { translationY = ... }`.
- Sizes depending on another node: `Modifier.layout { }`, `onSizeChanged`, `onLayoutRectChanged`
  where the Compose version has it, writing state read in layout or draw, never in composition.
- Never read `animateXAsState(...).value` in composition when a draw or layout lambda can read it.
- Never write state from measurement or draw callbacks in a way that triggers a new composition
  every frame.

## 7. Lazy layouts

- Always `key = { stable id }` and a `contentType`. Keys are unique across the whole list: prefix
  composite keys (`"section:$articleId:$categoryId"`).
- `itemsIndexed` instead of `indexOfFirst` inside items.
- `LazyVerticalGrid(GridCells.Adaptive(minSize))` with full-span headers when cards can sit side by
  side: one column on phones, more on tablets, same code.
- Build sections with `LazyListScope` / `LazyGridScope` extension functions, not with intermediate
  lists created in composition.
- No `BoxWithConstraints` / `SubcomposeLayout` in lazy items.

## 8. Stability, done right

- Do not add `@Stable`, `@Immutable` or immutable collections by reflex. With strong skipping,
  equality decides skipping; fix the real cause (a new instance per recomposition, a read too high).
- Classes from modules without the Compose compiler (domain, KMP shared models) can be declared
  stable in the stability configuration file instead of annotating them.
- `remember(keys) { }` for a pure computation of stable inputs; nothing heavy in composition
  without it.

## 9. Responsive

Follow Google's `adaptive` skill for window size classes, panes and postures. Defaults: decide on
width class and posture, not height; compact uses a bottom bar, medium and wider a navigation rail;
constrain reading width (`widthIn(max = ...)`) and let grids take extra columns.

## 10. Checklist before a PR

- [ ] Screen + private Content; previews render Content with fake state.
- [ ] One component per file, previews at the bottom of the same file (light + dark).
- [ ] No ViewModel, repository, Flow or MutableState below the Screen.
- [ ] No state read in a Screen or Content only to forward it: providers down to the nearest scope.
- [ ] Fast-changing values read in layout or draw lambdas.
- [ ] Lazy items keyed and typed, no index lookups in items.
- [ ] Shared component only if it is a design-system primitive, in its family file.
- [ ] Checked against Google's `jetpack-compose-performance` for anything performance-related.
