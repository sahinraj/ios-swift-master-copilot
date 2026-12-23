# Accessibility

## Contents
1. Accessibility baseline
2. VoiceOver in SwiftUI
3. Dynamic Type and layout
4. Color, contrast, motion, transparency
5. Input methods
6. Testing accessibility

---

## 1. Accessibility baseline (every screen)
- Every control reachable and operable with VoiceOver, Voice Control, Full Keyboard Access and Switch Control.
- Every non-text control has a meaningful label; images are either labeled or hidden.
- Text scales with Dynamic Type up to accessibility sizes without truncating critical info.
- Minimum hit target 44x44 pt.
- Information is never conveyed by color alone.
- Motion respects Reduce Motion; transparency respects Reduce Transparency.
- Status changes are announced.

## 2. VoiceOver in SwiftUI
```swift
HStack {
    Image(systemName: "airplane.departure")
        .accessibilityHidden(true)
    VStack(alignment: .leading) {
        Text(flight.number)
        Text(flight.departure, format: .dateTime.hour().minute())
    }
    Spacer()
    StatusBadge(status: flight.status)
}
.accessibilityElement(children: .combine)
.accessibilityAddTraits(.isButton)
.accessibilityHint("Opens flight details")
.accessibilityAction(named: "Acknowledge") { acknowledge(flight) }
```
- `accessibilityLabel`, `accessibilityValue`, `accessibilityHint` (short, optional), `accessibilityIdentifier` (UI tests only, not read aloud).
- Grouping: `.accessibilityElement(children: .combine | .contain | .ignore)`.
- Traits: `.isHeader` for section titles, `.isButton`, `.isSelected`, `.updatesFrequently`.
- Custom actions: `.accessibilityAction(named:)`; swipe actions and context menus are exposed automatically.
- Adjustable controls: `.accessibilityAdjustableAction { direction in }`.
- Rotors: `.accessibilityRotor("Alerts") { ForEach(alerts) { alert in AccessibilityRotorEntry(alert.title, id: alert.id) } }`.
- Sort order: `.accessibilitySortPriority`.
- Announcements: `AccessibilityNotification.Announcement("Sync complete").post()`.
- Charts: `accessibilityLabel`/`accessibilityValue` per mark and `AXChartDescriptor` for audio graphs.
- `.accessibilityRepresentation { }` to expose a custom control as a standard one (e.g. a custom slider as `Slider`).
- `Label` and `Button("Title", systemImage:)` provide labels automatically; icon-only buttons still need `labelStyle(.iconOnly)` with a real title.

## 3. Dynamic Type and layout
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

## 4. Color, contrast, motion, transparency
- Semantic colors adapt to Dark Mode and Increase Contrast. Custom asset colors need high-contrast variants.
- Target WCAG AA contrast (4.5:1 body text, 3:1 large text and UI components).
- `@Environment(\.colorSchemeContrast)`, `\.accessibilityDifferentiateWithoutColor` (add shapes/icons), `\.accessibilityReduceMotion`, `\.accessibilityReduceTransparency`, `\.accessibilityInvertColors` (mark photos `.accessibilityIgnoresInvertColors()`).
- Replace motion with fades when Reduce Motion is on.

## 5. Input methods
- Voice Control uses labels; keep them short and match visible text. Provide `.accessibilityInputLabels(["Sync", "Refresh"])` for alternatives.
- Full Keyboard Access and hardware keyboards: focusable controls, `.keyboardShortcut`, `.focusable()`, `onKeyPress`.
- Pointer on iPad/Mac: `.hoverEffect(.highlight)`, `.pointerStyle`.
- Large hit targets: `.contentShape(.rect)` and padding.

## 6. Testing accessibility
- Accessibility Inspector (Xcode > Open Developer Tool) with Audit.
- Xcode Previews: Dynamic Type variants, Dark Mode, Increase Contrast.
- XCUITest: `try app.performAccessibilityAudit()` (iOS 17+) with filters for known issues.
- Manual passes with VoiceOver and Voice Control on device for critical flows.
