# Accessibility: Dynamic Type and layout

## Dynamic Type and layout
- Use text styles (`.body`, `.headline`) or `Font.custom(_:size:relativeTo:)`.
- `@ScaledMetric(relativeTo: .body) private var iconSize = 24` for non-text dimensions.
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
- Avoid fixed heights on text containers. Allow wrapping (`lineLimit(nil)`), use `fixedSize(horizontal: false, vertical: true)` where needed.
- `dynamicTypeSize(...DynamicTypeSize.accessibility2)` to cap only where layout truly cannot adapt (tab bars, compact badges), never for body content.
