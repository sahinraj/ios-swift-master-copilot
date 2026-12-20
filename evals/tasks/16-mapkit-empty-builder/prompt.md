This file also uses MapKit. With Xcode 27 the build fails with "return type of property 'body' requires that 'EmptyMapContent' conform to 'View'" when SHOW_DEBUG is not set. Fix it.

```swift
import SwiftUI
import MapKit

struct DebugOverlay: View {
    var body: some View {
        Group {
            #if SHOW_DEBUG
            DebugPanel()
            #endif
        }
    }
}
```
