Xcode 27 reports "ambiguous use of 'opacity'" on this line. Fix it.

```swift
Text("Hold short")
    .overlay(Color.red.opacity(0.4).blendMode(.multiply))
```
