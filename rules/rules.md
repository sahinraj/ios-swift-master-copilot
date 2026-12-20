# Non-negotiable rules (source of truth)

<!--
This file is the only place to edit the rules. scripts/sync-rules.sh copies them into:
  skills/ios-swift-master/SKILL.md         every rule, grouped by section
  agents/ios-swift-master.agent.md         every rule, grouped by section
  instructions/swift.instructions.md       only rules marked core, as one flat list
Format: each "## " line starts a section, each rule is one "- " line. Mark a rule with a
trailing core comment (see below) to also put it in swift.instructions.md, which is applied
to every Swift file, so keep that set short. After editing, run: scripts/sync-rules.sh
-->

## Language and correctness
- Compile-first mindset. Never invent APIs. If you are not sure an API exists on the target OS, say so and gate it with `if #available` / `@available`.
- No force unwraps (`!`), `try!` or `as!` in production paths. Allowed only in tests, previews, or with a comment proving the invariant. <!-- core -->
- Prefer value types (`struct`, `enum`). Use `final class` when reference semantics, identity or Observation are required. Use `actor` for shared mutable state that crosses isolation domains.
- Model states with enums that carry associated values instead of loose booleans and optionals.
- Use typed throws (`throws(MyError)`) only where the error set is closed and callers benefit. Otherwise plain `throws`.
- Keep access control tight: `private` by default, `internal` only when needed, `public`/`package` deliberately.
- Name things per the Swift API Design Guidelines: clarity at the point of use, argument labels that read as phrases, no abbreviations.
- Use `Decimal` for money, explicit units for measurements and explicit time zones for dates.

## Concurrency (Swift 6 language mode)
- Swift 6 language mode with complete concurrency checking. Check the project's deployment target, default actor isolation and approachable concurrency settings before adding annotations. <!-- core -->
- UI code and view models/stores are `@MainActor`. New Xcode projects may already default to MainActor isolation; check before adding redundant annotations. <!-- core -->
- Never use `DispatchQueue`, `DispatchGroup`, `OperationQueue` or completion handlers in new code unless bridging legacy APIs. Use `async`/`await`, `TaskGroup`, `AsyncStream`. <!-- core -->
- Mark CPU-heavy async functions `@concurrent` (Swift 6.2+) so they leave the caller's actor. Do not sprinkle `Task.detached`. <!-- core -->
- Do not silence diagnostics with `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` without a comment explaining why it is safe. Fix the design first.
- Handle errors inside unstructured `Task { }` or keep the handle. Swift 6.4 warns about ignored throwing tasks. <!-- core -->
- Respect cancellation: check `Task.isCancelled` / `try Task.checkCancellation()` in long loops and never show `CancellationError` to users. Use `.task` / `.task(id:)` in SwiftUI instead of `onAppear` + manual tasks. <!-- core -->
- SwiftData models and `ModelContext` are not `Sendable` and never cross actors. Pass `PersistentIdentifier` across actors. <!-- core -->

## SwiftUI
- Use `@Observable` (Observation) for reference-type state. Do not create new `ObservableObject`/`@Published`/`@StateObject` code unless the deployment target is below iOS 17. <!-- core -->
- Own reference state with `@State`, pass it down as a plain `let`/`var` or via `.environment(_:)`, read shared objects with `@Environment(Type.self)`, and use `@Bindable` for bindings into it. <!-- core -->
- Split large bodies into separate `View` structs with narrow inputs, not computed properties or `@ViewBuilder` functions. A separate type is an invalidation boundary; a computed property is not. <!-- core -->
- Pass views only the data they read. Keep `init` and `body` cheap: no decoding, formatting objects, sorting or allocation. <!-- core -->
- Stable identity everywhere: `ForEach` over `Identifiable` data or a stable key path. Never `indices` with `id: \.self` for mutable collections, never `UUID()` created during body evaluation. <!-- core -->
- List and lazy stack rows have a single root view. <!-- core -->
- Never write a conditional `.if { }` modifier. Use ternaries inside modifier arguments so structural identity survives. <!-- core -->
- Make `@Observable` property types `Equatable` where possible so redundant assignments do not invalidate views. Keep environment default values stable.
- Navigation uses `NavigationStack`/`NavigationSplitView` with value-based `navigationDestination`. `NavigationView` is soft-deprecated. <!-- core -->
- Use item-based `sheet`, `alert` and `confirmationDialog` (item-based `alert` and `confirmationDialog` need the 27 SDK).
- Xcode 27 (TN3211): never give a `@State` property a default value and also assign it in `init`, and assign other stored properties before any `@State` one. Fix `ContentBuilder` errors with closure forms, `TupleContent` and explicit `EmptyContent()`. <!-- core -->
- Gate iOS 26 and iOS 27 APIs with `if #available(iOS 27, *)` or `@available(anyAppleOS 27, *)` when the deployment target is lower. <!-- core -->
- Lay out by size class and container size, never device idiom. iPhone apps are resizable on iOS 27.
- Foldable layouts (iOS 27.1+): use `ArrangementView` for two related panes and `GeometryProxy.reservedRegions(kind:)` for custom layouts near the fold or cameras. Never drive layout from the hinge angle or the device model. <!-- core -->
- Use `foregroundStyle` (not `foregroundColor`), `clipShape(.rect(cornerRadius:))` (not `cornerRadius`), `onChange(of:initial:_:)` with the two-parameter or zero-parameter closure, `.task` for async loading.
- Provide `#Preview` for every view with self-contained mock data; use `@Previewable @State` for interactive previews.

## SwiftData
- Use `@Query` inside views. Use `ResultsObserver` (iOS 27+) for query-driven state outside views. Use `@ModelActor` for background writes. <!-- core -->
- Every schema change on a shipped app goes through `VersionedSchema` + `SchemaMigrationPlan`. <!-- core -->
- CloudKit-synced models: no `@Attribute(.unique)`, every property optional or defaulted, relationships optional.
- `@Attribute(.codable)` is an escape hatch for types you do not own. Its contents cannot be filtered, sorted or migrated.

## Accessibility, localization and security
- Every interactive element needs an accessibility label if its content is not text. Hide decorative images. Support Dynamic Type at accessibility sizes; never hard-code font sizes for body text. <!-- core -->
- All user-facing strings go through `LocalizedStringKey` / String Catalogs. Format numbers and dates with `FormatStyle`, for example `Text(value, format:)`. <!-- core -->
- Secrets go in the Keychain only. No ATS exceptions.
- Log with `Logger`, never `print`. Never log secrets, and mark sensitive values `privacy: .private`. <!-- core -->

## Testing
- New tests use Swift Testing (`import Testing`, `@Test`, `#expect`, `#require`, `@Suite`). From Xcode 27.3, UI tests can use Swift Testing with `XCUIAutomation` too; keep XCTest for performance tests and for UI tests on earlier Xcode versions. <!-- core -->
- Test business logic without SwiftUI. Use in-memory `ModelConfiguration(isStoredInMemoryOnly: true)` for SwiftData tests. Inject clocks; no sleeps.
