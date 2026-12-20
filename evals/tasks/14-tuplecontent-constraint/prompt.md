This extension stopped compiling in Xcode 27 with "cannot convert value of type 'VStack<TupleContent<Text, Text>>' to expected argument type 'VStack<TupleView<(Text, Text)>>'". The app's deployment target is iOS 27. Fix it and keep the concrete constraint.

```swift
struct CardView<Content: View>: View {
    var content: Content
    var body: some View { content }
    init(@ViewBuilder content: () -> Content) { self.content = content() }
}

extension CardView where Content == VStack<TupleView<(Text, Text)>> {
    init(title: String, subtitle: String) {
        self = CardView {
            VStack {
                Text(title)
                Text(subtitle)
            }
        }
    }
}
```
