---
applyTo: "**/*.swift"
description: Swift, SwiftUI and SwiftData coding rules applied to every Swift file
---
# Swift coding rules

<!-- BEGIN GENERATED RULES: edit rules/rules.md, then run scripts/sync-rules.sh -->
- No force unwraps (`!`), `try!` or `as!` in production paths. Allowed only in tests, previews, or with a comment proving the invariant.
- Swift 6 language mode with complete concurrency checking. Check the project's deployment target, default actor isolation and approachable concurrency settings before adding annotations.
- UI code and view models/stores are `@MainActor`. New Xcode projects may already default to MainActor isolation; check before adding redundant annotations.
- Never use `DispatchQueue`, `DispatchGroup`, `OperationQueue` or completion handlers in new code unless bridging legacy APIs. Use `async`/`await`, `TaskGroup`, `AsyncStream`.
- Mark CPU-heavy async functions `@concurrent` (Swift 6.2+) so they leave the caller's actor. Do not sprinkle `Task.detached`.
- Handle errors inside unstructured `Task { }` or keep the handle. Swift 6.4 warns about ignored throwing tasks.
- Respect cancellation: check `Task.isCancelled` / `try Task.checkCancellation()` in long loops and never show `CancellationError` to users. Use `.task` / `.task(id:)` in SwiftUI instead of `onAppear` + manual tasks.
- SwiftData models and `ModelContext` are not `Sendable` and never cross actors. Pass `PersistentIdentifier` across actors.
- Use `@Observable` (Observation) for reference-type state. Do not create new `ObservableObject`/`@Published`/`@StateObject` code unless the deployment target is below iOS 17.
- Own reference state with `@State`, pass it down as a plain `let`/`var` or via `.environment(_:)`, read shared objects with `@Environment(Type.self)`, and use `@Bindable` for bindings into it.
- Split large bodies into separate `View` structs with narrow inputs, not computed properties or `@ViewBuilder` functions. A separate type is an invalidation boundary; a computed property is not.
- Pass views only the data they read. Keep `init` and `body` cheap: no decoding, formatting objects, sorting or allocation.
- Stable identity everywhere: `ForEach` over `Identifiable` data or a stable key path. Never `indices` with `id: \.self` for mutable collections, never `UUID()` created during body evaluation.
- List and lazy stack rows have a single root view.
- Never write a conditional `.if { }` modifier. Use ternaries inside modifier arguments so structural identity survives.
- Navigation uses `NavigationStack`/`NavigationSplitView` with value-based `navigationDestination`. `NavigationView` is soft-deprecated.
- Xcode 27 (TN3211): never give a `@State` property a default value and also assign it in `init`, and assign other stored properties before any `@State` one. Fix `ContentBuilder` errors with closure forms, `TupleContent` and explicit `EmptyContent()`.
- Gate iOS 26 and iOS 27 APIs with `if #available(iOS 27, *)` or `@available(anyAppleOS 27, *)` when the deployment target is lower.
- Foldable layouts (iOS 27.1+): use `ArrangementView` for two related panes and `GeometryProxy.reservedRegions(kind:)` for custom layouts near the fold or cameras. Never drive layout from the hinge angle or the device model.
- Use `@Query` inside views. Use `ResultsObserver` (iOS 27+) for query-driven state outside views. Use `@ModelActor` for background writes.
- Every schema change on a shipped app goes through `VersionedSchema` + `SchemaMigrationPlan`.
- Every interactive element needs an accessibility label if its content is not text. Hide decorative images. Support Dynamic Type at accessibility sizes; never hard-code font sizes for body text.
- All user-facing strings go through `LocalizedStringKey` / String Catalogs. Format numbers and dates with `FormatStyle`, for example `Text(value, format:)`.
- Log with `Logger`, never `print`. Never log secrets, and mark sensitive values `privacy: .private`.
- New tests use Swift Testing (`import Testing`, `@Test`, `#expect`, `#require`, `@Suite`). From Xcode 27.3, UI tests can use Swift Testing with `XCUIAutomation` too; keep XCTest for performance tests and for UI tests on earlier Xcode versions.
<!-- END GENERATED RULES -->
- For deeper guidance, read the ios-swift-master skill references if they are present in `.github/skills/` or `~/.copilot/skills/`.
