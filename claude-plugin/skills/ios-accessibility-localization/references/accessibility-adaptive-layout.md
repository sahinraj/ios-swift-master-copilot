# Accessibility: layouts that adapt to large text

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
