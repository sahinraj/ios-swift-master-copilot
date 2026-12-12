# Changelog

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
