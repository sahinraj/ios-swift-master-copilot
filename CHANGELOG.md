# Changelog

## Unreleased

Reference fixes for the iOS 26, iOS 27 and iOS 27.3 SDKs, and a release now has to pass the full checks before it is published.

### Fixed
- **Subscription pricing terms.** The StoreKit reference now reads monthly billing prices through `pricingModel` on iOS 27.3 and later, where `billingDisplayPrice` is deprecated, and keeps the earlier properties for iOS 26.4 to 27.2. It shows the localized `commitmentInfo.displayPrice` in place of the plain `price` (#51).
- **Opening the app from an App Intent.** The sample intent adds `supportedModes` for iOS 26 and keeps `openAppWhenRun`, deprecated in iOS 26, for earlier systems (#52).
- **Screen capture.** The security reference now prefers `sceneCaptureState` (iOS 17 and later). For older targets it pairs `UIScreen.capturedDidChangeNotification` with `UIScreen.isCaptured`, and says that `isCaptured` is deprecated in iOS 27 (#53).
- **Reference count.** The README tree said 21 reference files and now says 27. The lint fails when that number is out of date (#54).
- **Apple's built-in skills.** The README and two references named only two Apple skills in Xcode 27. They now say that Xcode 27.3 includes 15 (#55).

### Changed
- **Releases wait for the checks.** The release workflow runs the same validation as a pull request first, and only its publishing job can write to the repository (#56).

## 2.1.10 (December 2026)

The installer no longer deletes or replaces files, folders or symlinks that you made or edited.

### Fixed
- **Your own files and symlinks.** Install and uninstall took over any symlink with the name of a skill or agent, and any agent or instructions file that mentioned iOS Swift Master, and deleted it without a backup. The installer now touches only what it put there: symlinks to this package, and unedited copies of files that it installed. An install that finds something else in the way stops before changing anything and lists it. `--force` backs it up first, symlinks included (#50).
- **Your own Playbook agent.** A custom `ios-playbook.agent.md` was kept on the first install, then deleted by the second install or by an uninstall. It now stays (#49).
- **Files in installed skill folders.** Updating deleted files that you added to a skill folder and overwrote the ones you edited. Added files now stay, and edited ones need `--force`, which backs them up. Uninstalling leaves both in place.
- **The block in `copilot-instructions.md`.** With a start marker and no end marker, everything after the start marker was deleted. The installer now stops, says which line is wrong and changes nothing. A block with Windows line endings is updated in place instead of being added twice, and text you added inside the block is saved to a backup. Uninstalling leaves a file with no block as it is.
- **Backups.** Two `--force` runs in the same second could overwrite the first backup. Each backup now gets its own name.

### Changed
- **A record of what was installed.** Copied installs list their files in `.ios-swift-master-managed`, with one more such file in `.github/`, `~/.copilot/` or `~/.claude/`. Commit the one in `.github/` with the rest. Installs from earlier versions update and uninstall as before.

## 2.1.9 (December 2026)

The Claude plugin directory copy leaves out what it doesn't need after the directory's security scan refused it. The main skills and the Copilot install are unchanged.

### Changed
- **Claude plugin directory copy.** The accessibility and testing skills no longer link the two references that this copy leaves out (adaptive layout and Xcode Cloud CI) on GitHub, so no skill points Claude at content outside the plugin. The copy also leaves out the lines about exporting Xcode's agent skills into another tool's folder, third-party MCP servers, and simulator or device commands that install apps, grant privacy permissions or send pushes. `scripts/build-claude-plugin.sh` fails if any of these comes back.

## 2.1.8 (December 2026)

The baseline moves to Swift 6.4.4 and Xcode 27.3, and the Swift 6.5 notes list the newest Swift Evolution proposal in review.

### Changed
- **Baseline.** Every skill, the agent, the README and the website now name Swift 6.4.4 and Xcode 27.3, released December 14, 2026, as the current versions. They still named Swift 6.4.2, and most of them Xcode 27.2.
- **Swift Evolution status.** SE-0575 (`nowait` actor method calls and `@oneway` distributed methods) joins the in-review list. Its review runs December 22, 2026 to January 5, 2027.

## 2.1.7 (December 2026)

The bundled iOS Agent Playbook moves to 1.1.7.

### Changed
- **The Playbook agent reads these skills.** Copilot runs one custom agent at a time, so picking the iOS Playbook agent leaves out the iOS Swift Master agent. The Playbook agent now names the nine skills in this package and reads the `SKILL.md` of each one that fits the files it changes, then still runs a real build and tests. `playbook/` holds iOS Agent Playbook 1.1.7.

## 2.1.6 (December 2026)

The bundled iOS Agent Playbook moves to 1.1.6, with a fix from GitHub Copilot's next review of the awesome-copilot submission.

### Fixed
- **Multi-line literals in the audit.** The Playbook's `diff-audit.sh` took any `"""` as the end of a secret multi-line literal, so a `"""` inside a raw `#"""` literal, or an escaped `\"""` in a plain one, let the next lines print. A literal now ends only at its own delimiter, a secret closure or continued expression stays hidden after a literal inside it closes, and an assignment that opens a body is hidden to its closing brace. `playbook/` holds iOS Agent Playbook 1.1.6.

## 2.1.5 (December 2026)

The bundled iOS Agent Playbook moves to 1.1.5, with a fix from GitHub Copilot's next review of the awesome-copilot submission.

### Fixed
- **Continued secrets in the audit.** The Playbook's `diff-audit.sh` hid only the first line after a secret-named line, so a later piece of a secret split over several lines could print. It now hides every line of a secret expression until it ends, even past a comment, and the body of a secret computed property or closure to its closing brace. A function named after a secret still shows its body. `playbook/` holds iOS Agent Playbook 1.1.5.

## 2.1.4 (December 2026)

The bundled iOS Agent Playbook moves to 1.1.4, with fixes from GitHub Copilot's later reviews of the awesome-copilot submission.

### Fixed
- **Playbook script paths outside Claude Code.** The bundled Playbook skill ran its scripts through `${CLAUDE_SKILL_DIR}`, which only Claude Code sets. It now uses `<skill-dir>`, the folder that holds `SKILL.md`.
- **More secret forms in the audit.** The Playbook's `diff-audit.sh` now also hides basic auth headers, GitLab, npm and SendGrid tokens, connection strings and more key names (account, app, service and webhook keys). It follows a multi-line literal or next-line value across lines the change kept, and hides the line after a secret-named line that ends in `+`, `??`, `(`, `[` or `,`. `playbook/` holds iOS Agent Playbook 1.1.4.

## 2.1.3 (December 2026)

The bundled iOS Agent Playbook's diff audit now hides every common form of a secret, not only a string assigned to a secret-named property.

### Fixed
- **Secrets in the audit output.** In 2.1.2 the Playbook's `diff-audit.sh` hid a line only when it assigned a string to a name like a password, secret, token or API key, so other forms could still print a credential. Every rule now lists a line by file and line only when it names a secret in any letter case, holds a value shaped like a credential (a private key, an AWS, GitHub, Slack, Stripe or Google key, a JWT, a bearer token, a URL with a user and password, or a long base64 run), or continues a multi-line literal or next-line value that a secret-named line started, even past a comment or blank line. The secrets rule also finds raw and optional string declarations, dictionary keys, `KEY=value` and plist text. `playbook/` holds the final iOS Agent Playbook 1.1.3.

## 2.1.2 (December 2026)

The bundled iOS Agent Playbook moves to 1.1.3, which keeps secrets out of the diff audit output.

### Fixed
- **Secrets in the audit output.** The Playbook's `diff-audit.sh` listed the text of a line that assigns a string literal to a name like a password, secret, token or API key, so a real credential could reach the agent's context or a log. Every rule now lists such a line by file and line only. `playbook/` holds iOS Agent Playbook 1.1.3.

## 2.1.1 (December 2026)

The changes made for the Claude plugin directory since 2.1.0, now in a release, plus two fixes found in an audit.

### Changed
- **Accessibility references.** `accessibility-localization.md` is now seven files: `accessibility-voiceover.md`, `accessibility-scaled-metrics.md`, `accessibility-adaptive-layout.md`, `accessibility-type-size-limits.md`, `accessibility-color-motion.md`, `accessibility-input-testing.md` and `localization.md`. The content is the same, and the skill's routing table points to each one, so a task loads less. The package now has 27 reference files.
- **Examples.** Closure parameters are named instead of `$0` in the SwiftData and SwiftUI one-line examples, and the Dynamic Type examples are full fenced Swift samples.
- **Wording.** A few lines that the directory read as commands or credential access are reworded, with the same meaning.
- **Display name.** The Claude plugin's display name is "iOS Swift Master by Sahin Nisar Raj".

### Added
- **Claude plugin directory copy.** `claude-plugin/` is built from the main files by `scripts/build-claude-plugin.sh`, and CI fails if it is out of date. It leaves out the installer, scripts, website, Copilot agent, bundled Playbook and the Xcode Cloud reference, which it linked on GitHub until 2.1.9.

### Fixed
- **Claude plugin directory copy.** It no longer carries the icon. The iOS Playbook copy has none and was approved, and the directory takes a listing icon only on the first save.
- **Weekly update check.** A rejected, withdrawn or returned proposal that the skill already describes that way on every line that cites it is listed as already marked, not as something to fix. The check flagged SE-0554, which the skill already calls rejected.

## 2.1.0 (December 2026)

The Copilot install now includes the iOS Agent Playbook, so this package matches the iOS Swift Master plugin in awesome-copilot: nine Swift skills and the Playbook skill, with the iOS Swift Master and iOS Playbook agents.

### Added
- **iOS Agent Playbook 1.1.2.** `playbook/` holds the `ios-playbook` skill and the `ios-playbook.agent.md` agent from [sahinraj/ios-agent-playbook](https://github.com/sahinraj/ios-agent-playbook), with all three rounds of awesome-copilot review fixes. Its note on domain skills names the nine skills in this package. `scripts/sync-playbook.sh` copies a newer release in.
- **Installer.** Personal and project installs add the Playbook skill and agent next to the nine skills, and `--claude` adds the skill to `.claude/skills` too. `--no-playbook` leaves it out. A Playbook you installed yourself, or with its own installer, is kept on install and uninstall. `verify` shows the Playbook's version and where it is installed.
- **Checks.** The lint checks the copied Playbook, and new tests cover the sync script and the Playbook install, uninstall and opt-out.

### Unchanged
- **Claude Code plugin.** The `ios-swift-master` plugin still holds the nine Swift skills. Install the Playbook in Claude Code with `/plugin install ios-playbook@ios-swift-master`, as before.

## 2.0.0 (December 2026)

The single `ios-swift-master` skill is now nine focused skills, so an agent loads only the area a task touches instead of routing through 21 references. This follows the maintainer review of the awesome-copilot submission.

### Changed
- **Nine skills.** `swift-language`, `swift-concurrency`, `swiftui`, `swiftdata`, `ios-version-upgrades`, `ios-app-architecture`, `ios-platform-features`, `ios-accessibility-localization` and `ios-testing-debugging`. Each has its own description, routing table and references. The 21 reference files moved with their skills, and their links now name the skill that holds them. The fixes below are the only other changes.
- **Rules per skill.** Each skill carries the "Every task" rules plus the sections it needs. The custom agent still carries every rule and now points to the skills instead of single files. Shared text (baseline, workflow, response style, the list of skills) lives in `rules/workflow.md`, and `scripts/sync-rules.sh` writes it into every skill.
- **Every task rules.** "Never invent APIs" and the silencer rule now come first in `rules/rules.md`, under "Every task", so every skill has them.
- **Installer.** Installs all nine skills, and removes the old `ios-swift-master` skill when it installed it. `verify` warns if an old copy is left.

### Fixed
These come from GitHub Copilot's reviews of the awesome-copilot submission and a full pass over every code example.
- **Finding skills.** The agent loads skills by name when they come from a plugin install, and otherwise checks each skill's folder on its own, so a project with unrelated skills in `.github/skills/` no longer hides the installed ones.
- **Cancelled loads.** The schedule and crew stores treat `URLError(.cancelled)` as a cancel, not a failure, and go back to `.idle`. The sync engine no longer records a cancelled run as a failure. The crew store now logs the error privately before it shows its fixed message.
- **StoreKit consumables.** Each consumable is credited to the account in its `appAccountToken`, never to whoever is signed in when the transaction arrives. A transaction with no token stays unfinished. The transaction listener runs in its own task, so a slow entitlement refresh can't hold up a purchase, and a non-renewing pass's end date uses a fixed Gregorian calendar in GMT, so a change in Settings can't move it. An auto-renewable subscription whose period or grace period ends at or before the clock floor no longer grants access.
- **Paging.** The SwiftData paging example counts the total with a descriptor that has no `fetchLimit` or `fetchOffset`, since `fetchCount` honors both.
- **Smaller fixes.** JSON requests set `Content-Type`; `.serialized` is described as one at a time, not in order; explicit `any` is required only with the `ExistentialAny` feature; the Foundation Models guide uses `.maximumCount(3)` for "up to three"; the test trait uses `AppClock` instead of a type named `Clock`; the swipe example no longer hides the delete swipe; the immersive space toggle doesn't dismiss a space that never opened and is disabled while a space opens or closes; the sync alert shows a fixed message instead of raw error text; and the architecture store template calls the `days` closure without an argument label, so it compiles.

### Upgrading
- Run the install again (one-line, personal or project). Your own `ios-swift-master` folder, if you made one, is left alone with a warning.
- Invoke a skill by its name, like `/swiftui` or `/swiftdata`. `/ios-swift-master` no longer exists. In Claude Code, run `/plugin marketplace update ios-swift-master`.

## 1.3.4 (December 2026)

### Changed
- **Silencer rule.** It now matches the iOS Agent Playbook. A new `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency`, `try!`, `as!` or lint suppression is a last resort that needs the user's OK and a comment saying why it is safe, and the report explains each one. `try!` and `as!` in tests and previews need neither. Before, a comment alone was enough, and `try!`, `as!` and lint suppressions were not covered. The skill, the Copilot agent, the instructions file, the concurrency reference and the review checklist now say the same thing.

## 1.3.3 (December 2026)

Follow-up to the fifth GitHub Copilot review of the awesome-copilot submission, which asked for a closer look at cancellation, task lifetimes and error logging.

### Fixed
- **Error logging.** Examples log the error's type as public and its description as private, since error text can hold URLs, file paths, server messages or decoded values. The logging section explains why.
- **Error messages.** The crew store shows a fixed, localized message instead of raw error text. The networking reference warns that `DecodingError` text can quote response values.
- **Task lifetimes.** `LiveTracker` ends its loop when its owner is gone and cancels its task in an `isolated deinit`. The `Observations` example keeps its task handle so it can be cancelled, and the ARKit example notes that `anchorUpdates` runs until its task is cancelled.

## 1.3.2 (December 2026)

Fixes from the second GitHub Copilot review of the awesome-copilot submission.

### Fixed
- **StoreKit 2 consumables.** `deliver(_:)` credits a consumable once, keyed by `transaction.id`, through a `ConsumableLedger`, and the transaction is finished only after the credit is saved. A refunded consumable is never credited, and `revoke(transactionID:)` takes back a credit already given. If saving fails, the transaction stays unfinished and StoreKit delivers it again.
- **StoreKit 2 expiry.** The store publishes `accessChangesAt`, the next time a period, billing grace period or pass ends. The app refreshes entitlements then, on every subscription status change and whenever it becomes active, so access ends on time while the app stays open.
- **Device clock.** "Now" is never earlier than the newest App Store-signed date or the latest time the app has seen, and the reference explains why real enforcement belongs on a server, with an offline policy.
- **Overlapping entitlement refreshes.** `refreshEntitlements()` tags each run and only the newest one publishes, so an older run can't restore access after a refund.
- **Overlapping loads.** Both store examples tag each load and let only the newest one write state, so a slow older request can't replace newer data. A cancelled load goes to `.idle`, never back to `.loading`.
- **Swift Evolution status.** SE-0568, SE-0569 and SE-0572 move from in review to accepted. SE-0573 and SE-0574 join the in-review list.

## 1.3.1 (December 2026)

Fixes from the GitHub Copilot code review of the awesome-copilot submission.

### Fixed
- **StoreKit 2.** Access is granted only from `refreshEntitlements()`, at launch and after every transaction, never from a single transaction that may be expired, revoked or upgraded. Non-renewing subscriptions are checked against an end date the app owns, since `currentEntitlements` keeps them after they end.
- **Cancellation.** The architecture sample puts the previous state back when a load is cancelled, so no spinner is left on screen. `APIClient` reports cancellation as `APIError.cancelled` instead of a fake HTTP error or a transport error.
- **Keychain.** `Keychain.save` updates the item in place and adds it only when missing, so a failed write never deletes the saved credential.
- **SwiftData.** `rollback()` is documented as discarding every unsaved change in the context. Edit sheets use a draft struct or their own `ModelContext`.
- **Availability.** The rule now gates each API on the release that introduced it (iOS 26 or iOS 27), in the skill, agent and instructions.
- **Skill description.** The keyword triggers apply only in a Swift or Apple platform project.

## 1.3.0 (December 2026)

Builds and tests instead of a mental compile, installs as a Claude Code plugin, and covers four new areas.

### Added
- **Claude Code plugin and marketplace.** `/plugin marketplace add sahinraj/ios-swift-master-copilot`, then `/plugin install ios-swift-master@ios-swift-master`. The marketplace also lists the iOS Agent Playbook. `./install.sh project <repo> --claude` copies the skill into `.claude/skills/` for a team that commits it.
- **Build and test step.** The skill and the agent now build the smallest covering target and run its tests before handing back, report the commands, and only fall back to a mental compile when they can't build.
- **Four reference files:** `storekit.md` (StoreKit 2 purchases, entitlements, store views, offers, testing), `visionos-realitykit.md` (volumes, immersive spaces, `RealityView`, ECS, ARKit), `swift-cxx-interop.md` (interop mode, module maps, `<swift/bridging>`, `std` types) and `xcode-cloud-ci.md` (`ci_scripts`, environment variables, plugin and macro trust, `xcodebuild` in GitHub Actions). The package now has 21 references.
- **Benchmark.** Eight new tasks (20 in all): the Xcode 27 `@State` and `ContentBuilder` changes, Swift Testing UI tests, the iPhone Duo hinge, StoreKit 2 entitlements and Xcode Cloud scripts. `evals/run.sh` runs every task through Claude Code or Copilot CLI with or without the skill, and `evals/compile.sh` type-checks the answers on a Mac.
- **Checks.** `scripts/lint.sh` (skill name and description length, both routing tables, relative links, CHANGELOG version) runs in CI. A Monday workflow runs `scripts/watch.sh`, which checks every cited Swift Evolution proposal and every link and keeps one issue up to date.
- Issue forms for out-of-date guidance and install problems.

### Fixed
- **Xcode 27 `@State` (TN3211).** Assign other stored properties before any `@State` property in `init`, or the build fails. An inline default plus an `init` assignment can compile and still drop the `init` value at runtime. Added the `TupleContent`, `EmptyContent()`, overlay ambiguity and chart builder fixes from the technote.

### Changed
- The rules and the always-loaded skill text are shorter. Every rule and API name is kept.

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
