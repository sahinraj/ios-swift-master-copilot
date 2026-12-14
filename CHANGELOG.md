# Changelog

## 1.2.0 (December 2026)

Refreshed against the Xcode 27.3 RC release notes and the latest swift-evolution text.

### Added
- **Xcode 27.3 RC**: UI tests can now use Swift Testing with `XCUIAutomation`. The testing rule and `testing.md` say so, and XCTest stays the choice for performance tests and for UI tests on earlier Xcode versions.
- `XCUIHinge` (`XCUIDevice.shared.hinge`) for iPhone Duo UI tests, with an example and Apple's caveats about display switching and physical devices.
- SE-0526's December 2026 amendment in the Swift 6.5 preview: deadlines respect cancellation shields, and `Task.activeDeadline(for:)` defaults to `ContinuousClock`.

### Fixed
- The SwiftUI performance guides no longer point to the View Body and View Properties instruments, which Xcode 27.3 removes. They point to the SwiftUI instrument.

### Changed
- The non-negotiable rules now live in one file, `rules/rules.md`. `scripts/sync-rules.sh` copies them into `SKILL.md`, the custom agent and `swift.instructions.md`, and CI fails when a copy drifts.
- The skill and the agent now carry the same rule set. The skill gains rules that only the agent had (for example the Xcode 27 `@State` initializer rule, item-based sheets and alerts, Keychain-only secrets, `Decimal` for money), and the agent gains rules that only the skill had (for example typed throws, `foregroundStyle`, `#Preview` with `@Previewable`).
- `swift.instructions.md` uses the same wording as the full rules for its subset, and now also covers `@ViewBuilder` splitting, `ResultsObserver` and `privacy: .private` logging.

## 1.1.0 (December 2026)

Refreshed against Swift 6.4.2, Xcode 27.2 and the iOS 27.1 SDK.

### Fixed
- `withContinuousObservation(options:)` in the SwiftData and concurrency guides didn't exist. It is now `withContinuousObservationTracking(options:_:)` (SE-0506).
- `toolbarMinimizeBehavior(_:for:)` is now Apple's actual name, `toolbarMinimizationBehavior(_:for:)`.
- Swift Testing "retry support" now describes what shipped: `swift test --maximum-repetitions` and `--repeat-until`.

### Added
- **iPhone Duo (iOS 27.1)**: `ArrangementView` (split and overlay styles), `ReservedRegion` for the fold and cameras, `onHingeChange`, vertical-axis toolbars, `CameraCaptureAccessory`, and a new rule to lay out for the fold with these APIs rather than the hinge angle.
- **Swift 6.4 details**: advanced observation tracking, `Iterable`, borrow and mutate accessors, `Ref`/`MutableRef`, `UniqueBox`, `UniqueArray`, Swift Build as SwiftPM's default, SBOM generation, Subprocess 1.0, `CustomTestReflectable` and `Transferable` attachments.
- **Swift 6.5 preview**: `withDeadline`, split continuations, `Task.currentID`, same-file memberwise inits, SwiftPM configuration-conditional dependencies and build caching, and Swift Testing tag filtering and `.taskLocal`. The section is clearly marked, because none of it builds with Xcode 27.2.
- Smaller 2027 SwiftUI additions: `.crossFade` sheets and `GestureInputKinds`.
- Notes on the iOS 27.1 UIKit layout margin change, Xcode 27.1 and 27.2, and the CocoaPods read-only date.
- Two benchmark tasks: observation tracking outside views, and an iPhone Duo layout.
- `evals/collect.sh`, a guided collector for benchmark runs.

## 1.0.0 (September 2026)

First public release: the Swift 6.4 skill, the custom Copilot agent, 17 reference guides, the project and personal installers, the validation tests and the documentation.
