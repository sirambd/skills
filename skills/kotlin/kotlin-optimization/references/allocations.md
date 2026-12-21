# Allocation patterns

What each common construct allocates, and the cheaper equivalent. "Hot path" means code that runs
per frame, per item, per request or per emission.

| Construct | Allocates | Cheaper |
|---|---|---|
| `list.filter { }.map { }` | 2 lists | `mapNotNullTo(ArrayList(n)) { if (ok) f(it) else null }` or a loop |
| `list.map { a to b }.toMap()` | list + n `Pair` + map | loop writing `map[a] = b` into `HashMap(n)` |
| `filter { }.size` / `.isEmpty()` | list | `count { }` / `none { }` |
| `filter { }.first()` | list | `first { }` |
| `sortedBy { }.first()` | list + sort | `minBy { }` |
| `map { }.sum()` | list | `sumOf { }` |
| `groupBy { }.mapValues { it.value.size }` | map of lists + map | `groupingBy { }.eachCount()` |
| `list.indexOfFirst { }` inside `forEachIndexed` / lazy items | O(n²) | `itemsIndexed` / index from the loop |
| `xs.firstOrNull { it.id == id }` in a loop | O(n·m) | `associateBy` once, then `map[id]` |
| `toList()` / `toMutableList()` copies | list | return the builder you filled as `List` |
| `joinToString` on a list built for it | list + string | `buildString { }` |
| `Enum.values()` | array copy per call | `Enum.entries` (1.9+) |
| `Regex("...")` in a function | regex compile per call | `private val` at top level |
| `listOf(a, b).forEach { }` | list + iterator | call twice or `for` over an existing list |
| `forEach { }` with captured `var` | Ref object for the var | `for (x in list)` |
| Non-inline lambda capturing state, per item | lambda per item | `inline` helper, or hoist the lambda |
| `Pair<Int, Int>` | object + 2 boxes | `data class` with `Int` fields, or `value class` over `Long` |
| `Int?` in a collection or field | box | `IntArray`, sentinel value |
| `List<Int>` large | n boxes | `IntArray` |
| `by lazy { }` single-thread | lock + holder | `lazy(NONE)` or eager `val` |
| `String.format(...)` | formatter + varargs array | string template |
| `"a" + b + "c" + d` in a loop | intermediate strings | `buildString` / template |
| `vararg` call | array per call | overloads for the common arities on hot paths |

## Grouping in one pass, keeping order

```kotlin
fun groupByCategory(items: List<Item>): Map<String, List<Item>> {
    val groups = LinkedHashMap<String, MutableList<Item>>()
    for (item in items) groups.getOrPut(item.categoryId) { ArrayList() }.add(item)
    return groups
}
```

## Join without the temporary list

```kotlin
fun summary(lines: List<Line>): String = buildString(lines.size * 16) {
    for ((index, line) in lines.withIndex()) {
        if (index > 0) append(", ")
        append(line.quantity).append(" x ").append(line.name)
    }
}
```

## Sizing hash maps

On the JVM, `HashMap(n)` takes a capacity and resizes at 75 % load. For a large map whose final size
is known, pass `(n / 0.75f).toInt() + 1` to avoid the rehash. On small or cold maps, `HashMap(n)` is
enough: do not over-engineer it.

## When a chain is fine

- Cold paths: configuration, tests, one-off migrations, error messages.
- Lists that are tiny by construction (two or three items) and not called in a loop.
- When the loop version would be clearly harder to read and the code is not measurably hot.
