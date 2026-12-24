# Accessibility: Dynamic Type and layout

## Dynamic Type and layout
- Use text styles (`.body`, `.headline`) or `Font.custom(_:size:relativeTo:)`.
- Scale non-text dimensions, such as icon sizes, with `ScaledMetric`:

```swift
struct FlightIcon: View {
    @ScaledMetric(relativeTo: .body) private var iconSize = 24

    var body: some View {
        Image(systemName: "airplane").frame(width: iconSize, height: iconSize)
    }
}
```

- Switch layouts at large sizes:

```swift
struct StatRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String, icon: String, value: String

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        layout { Label(title, systemImage: icon); Spacer(); Text(value) }
    }
}
```

- Or `ViewThatFits`.
- Avoid fixed heights on text containers. Allow wrapping with `lineLimit(nil)`, and use `fixedSize(horizontal: false, vertical: true)` where needed.
- Cap Dynamic Type only where layout truly cannot adapt (tab bars, compact badges), never for body content:

```swift
TabBadge(count: unread)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
```
