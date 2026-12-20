After moving to Xcode 27 this view always shows 0, never 42. Fix it.

```swift
struct CounterView: View {
    @State private var counter: Int = 0

    init() {
        self.counter = 42
    }

    var body: some View { Text("\(counter)") }
}
```
