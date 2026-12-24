# Non-negotiable rules (source of truth)

<!--
This file is the only place to edit the rules. scripts/sync-rules.sh copies them into:
  agents/ios-swift-master.agent.md         every rule, grouped by section
  skills/<skill>/SKILL.md                  "Every task" plus the sections named on the
                                           skill's "rules:" comment line, wrapped in the
                                           shared text from rules/workflow.md
  instructions/swift.instructions.md       only rules marked core, as one flat list
Format: each "## " line starts a section, each rule is one "- " line. Mark a rule with a
trailing core comment (see below) to also put it in swift.instructions.md, which is applied
to every Swift file, so keep that set short. After editing, run: scripts/sync-rules.sh
-->

## Every task
- Never invent APIs. If unsure an API exists on the target OS, say so and gate it with `if #available` / `@available`.
- Never silence a diagnostic just to get past the compiler. Fix the design first. A new `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency`, `try!`, `as!` or lint suppression goes in only as a last resort, with the user's OK and a comment at that line saying why it is safe, and the report explains each one. `try!` and `as!` in tests and previews need neither. <!-- core -->

## Language and correctness
- No force unwraps (`!`), `try!` or `as!` in production paths. A force unwrap needs a comment proving the invariant; a new `try!` or `as!` outside tests and previews follows the silencer rule. <!-- core -->
- Prefer value types (`struct`, `enum`). Use `final class` for reference semantics, identity or Observation, and `actor` for shared mutable state across isolation domains.
- Model states with enums with associated values, not loose booleans and optionals.
- Typed throws (`throws(MyError)`) only for a closed error set callers benefit from; otherwise plain `throws`.
- Tight access control: `private` by default, `internal` when needed, `public`/`package` deliberately.
- Follow the Swift API Design Guidelines: clarity at the point of use, labels that read as phrases, no abbreviations.
- `Decimal` for money, explicit units for measurements, explicit time zones for dates.

## Concurrency (Swift 6 language mode)
- Swift 6 language mode, complete concurrency checking. Check the deployment target, default actor isolation and approachable concurrency settings before adding annotations. <!-- core -->
- UI code and view models/stores are `@MainActor`. New projects may already default to MainActor isolation; don't add redundant annotations. <!-- core -->
- No `DispatchQueue`, `DispatchGroup`, `OperationQueue` or completion handlers in new code except to bridge legacy APIs. Use `async`/`await`, `TaskGroup`, `AsyncStream`. <!-- core -->
- Mark CPU-heavy async functions `@concurrent` (Swift 6.2+) so they leave the caller's actor. No scattered `Task.detached`. <!-- core -->
- Handle errors inside unstructured `Task { }` or keep the handle. Swift 6.4 warns about ignored throwing tasks. <!-- core -->
- Check `Task.isCancelled` / `try Task.checkCancellation()` in long loops; never show `CancellationError` to users. In SwiftUI use `.task` / `.task(id:)`, not `onAppear` plus a manual task. <!-- core -->
- SwiftData models and `ModelContext` are not `Sendable` and never cross actors; share the `PersistentIdentifier` instead. <!-- core -->

## SwiftUI
- `@Observable` for reference-type state. No new `ObservableObject`/`@Published`/`@StateObject` unless the deployment target is below iOS 17. <!-- core -->
- Own reference state with `@State`, pass it down as a plain `let`/`var` or via `.environment(_:)`, read shared objects with `@Environment(Type.self)`, and use `@Bindable` for bindings into it. <!-- core -->
- Split large bodies into separate `View` structs with narrow inputs, not computed properties or `@ViewBuilder` functions; only a separate type is an invalidation boundary. <!-- core -->
- Pass views only the data they read. Keep `init` and `body` cheap: no decoding, formatting objects, sorting or allocation. <!-- core -->
- Stable identity: `ForEach` over `Identifiable` data or a stable key path. Never `indices` with `id: \.self` for mutable collections, never `UUID()` made in `body`. <!-- core -->
- List and lazy stack rows have a single root view. <!-- core -->
- No conditional `.if { }` modifier. Use ternaries inside modifier arguments to keep structural identity. <!-- core -->
- Make `@Observable` property types `Equatable` where possible so redundant assignments don't invalidate views. Keep environment defaults stable.
- `NavigationStack`/`NavigationSplitView` with value-based `navigationDestination`. `NavigationView` is soft-deprecated. <!-- core -->
- Use item-based `sheet`, `alert` and `confirmationDialog` (item-based `alert` and `confirmationDialog` need the 27 SDK).
- Xcode 27 (TN3211): never give a `@State` property a default value and also assign it in `init`, and assign other stored properties before any `@State` one. Fix `ContentBuilder` errors with closure forms, `TupleContent` and explicit `EmptyContent()`. <!-- core -->
- Gate each API on the release that introduced it (`if #available(iOS 26, *)` for iOS 26 APIs, `if #available(iOS 27, *)` or `@available(anyAppleOS 27, *)` for iOS 27 ones) when the deployment target is lower. <!-- core -->
- Lay out by size class and container size, never device idiom; iPhone apps are resizable on iOS 27.
- Foldable layouts (iOS 27.1+): use `ArrangementView` for two related panes and `GeometryProxy.reservedRegions(kind:)` for custom layouts near the fold or cameras. Never drive layout from the hinge angle or the device model. <!-- core -->
- Use `foregroundStyle` (not `foregroundColor`), `clipShape(.rect(cornerRadius:))` (not `cornerRadius`), and `onChange(of:initial:_:)` with a two- or zero-parameter closure.
- Every view gets a `#Preview` with self-contained mock data; `@Previewable @State` for interactive previews.

## SwiftData
- `@Query` inside views, `ResultsObserver` (iOS 27+) for query-driven state outside views, `@ModelActor` for background writes. <!-- core -->
- Every schema change on a shipped app goes through `VersionedSchema` + `SchemaMigrationPlan`. <!-- core -->
- CloudKit-synced models: no `@Attribute(.unique)`, every property optional or defaulted, relationships optional.
- `@Attribute(.codable)` is an escape hatch for types you don't own; its contents can't be filtered, sorted or migrated.

## Accessibility, localization and security
- Label every interactive element whose content isn't text. Hide decorative images. Support Dynamic Type at accessibility sizes; no hard-coded body font sizes. <!-- core -->
- User-facing strings go through `LocalizedStringKey` / String Catalogs. Format numbers and dates with `FormatStyle`, e.g. `Text(value, format:)`. <!-- core -->
- Secrets go in the Keychain only. No ATS exceptions.
- Log with `Logger`, never `print`. Never log secrets; mark sensitive values `privacy: .private`. <!-- core -->

## Testing
- New tests use Swift Testing (`import Testing`, `@Test`, `#expect`, `#require`, `@Suite`). From Xcode 27.3 UI tests can too, with `XCUIAutomation`; keep XCTest for performance tests and UI tests on earlier Xcode. <!-- core -->
- Test logic without SwiftUI. SwiftData tests use `ModelConfiguration(isStoredInMemoryOnly: true)`. Inject clocks; no sleeps.
