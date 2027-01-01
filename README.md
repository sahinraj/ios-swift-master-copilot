# iOS Swift Master for GitHub Copilot

![iOS Swift Master: principal-level Swift engineering guidance for coding agents](docs/assets/social-preview.png)

[![Validate](https://github.com/sahinraj/ios-swift-master-copilot/actions/workflows/validate.yml/badge.svg)](https://github.com/sahinraj/ios-swift-master-copilot/actions/workflows/validate.yml)
[![Release](https://img.shields.io/github/v/release/sahinraj/ios-swift-master-copilot)](https://github.com/sahinraj/ios-swift-master-copilot/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-62e6bd.svg)](LICENSE)

Nine focused skills, a custom agent and an instruction set that make GitHub Copilot an expert in Swift 6.4, SwiftUI and SwiftData for the 2027 SDKs (iOS 27 and 27.1, Xcode 27.2 and 27.3), plus the [iOS Agent Playbook](https://github.com/sahinraj/ios-agent-playbook) skill and agent for planning, slicing and verifying larger changes. It works in VS Code, Copilot CLI, Copilot cloud agent, Copilot code review and Copilot for Xcode, and the same skills also work in Claude Code.

Version 2.1.10 (December 2026), built against Swift 6.4.4 and Xcode 27.3, the WWDC26 SwiftUI and SwiftData releases and the iOS 27.1 iPhone Duo APIs, with a preview of Swift 6.5. See [CHANGELOG.md](CHANGELOG.md) for what changed.

This is an independent community project and is not affiliated with or endorsed by Apple, GitHub, Microsoft, or Anthropic.

[Website](https://sahinraj.github.io/ios-swift-master-copilot/) · [Latest release](https://github.com/sahinraj/ios-swift-master-copilot/releases/latest) · [Report an issue](https://github.com/sahinraj/ios-swift-master-copilot/issues)

## Quick start

One line, for your user account (VS Code and Copilot CLI):

```bash
curl -fsSL https://sahinraj.github.io/ios-swift-master-copilot/install.sh | bash
```

Add Claude Code too, or install into a repo for Copilot for Xcode and your team:

```bash
curl -fsSL https://sahinraj.github.io/ios-swift-master-copilot/install.sh | bash -s -- personal --claude
curl -fsSL https://sahinraj.github.io/ios-swift-master-copilot/install.sh | bash -s -- project ~/path/to/YourApp
```

The script clones the repo into `~/.ios-swift-master` (override with `IOS_SWIFT_MASTER_HOME`), verifies the package and runs `install.sh` with your arguments. Run it again any time to update. If you'd rather read the script first, see [docs/install.sh](docs/install.sh) or use the manual install below.

## What's inside

```
ios-swift-master-copilot/
├── install.sh                                  Installer (personal, project, uninstall, verify)
├── .claude-plugin/                             Claude Code plugin and marketplace manifests
├── claude-plugin/                              Copy for the Claude plugin directory, built by scripts/build-claude-plugin.sh
├── CHANGELOG.md                                Release notes
├── rules/rules.md                              Source of truth for the non-negotiable rules
├── scripts/sync-rules.sh                       Copies the rules into the skills, agent and instructions
├── scripts/lint.sh, scripts/watch.sh           Package lint, and the weekly check for stale proposals and links
├── rules/workflow.md                           Shared workflow, response style and skill list for every skill
├── skills/                                     Nine focused skills; each loads only its own references
│   ├── swift-language/                         Language guide and reference, C++ interop
│   ├── swift-concurrency/                      Actors, isolation, Sendable, tasks, cancellation
│   ├── swiftui/                                Data flow, layout, navigation, identity and performance
│   ├── swiftdata/                              Models, queries, migrations, CloudKit, observers
│   ├── ios-version-upgrades/                   Swift 6.0 to 6.4, 6.5 preview, Liquid Glass, 2027 SwiftUI, iPhone Duo
│   ├── ios-app-architecture/                   Modules, DI, networking, security, privacy, enterprise iPad
│   ├── ios-platform-features/                  UIKit interop, widgets, App Intents, StoreKit 2, visionOS
│   ├── ios-accessibility-localization/         VoiceOver, Dynamic Type, String Catalogs, FormatStyle
│   └── ios-testing-debugging/                  Swift Testing, XCTest, Instruments, Xcode Cloud, code review
│       ├── SKILL.md                            Each skill: routing table, its rules and the shared workflow
│       └── references/                         Loaded on demand, only when a task needs them (27 files in all)
├── evals/                                      Benchmark tasks and scorer (with vs without the skill)
├── agents/ios-swift-master.agent.md            "iOS Swift Master" custom agent
├── playbook/                                   iOS Agent Playbook skill and agent, copied by scripts/sync-playbook.sh
└── instructions/
    ├── swift.instructions.md                   Always-on rules for **/*.swift
    └── copilot-instructions-block.md           Block merged into .github/copilot-instructions.md
```

### How the pieces work together

| Piece | When Copilot uses it | Works in |
|---|---|---|
| Skills (`SKILL.md` + references) | Each loads automatically when your prompt matches its description, or on demand with its name, like `/swiftui` | VS Code, Copilot CLI, cloud agent, code review, Claude Code |
| Custom agent | When you pick "iOS Swift Master" in the agent dropdown | VS Code, Copilot CLI, Copilot for Xcode |
| `swift.instructions.md` | Every request that touches a `.swift` file | VS Code, Copilot for Xcode |
| `copilot-instructions.md` block | Every request in the repo | VS Code, Copilot for Xcode, GitHub.com |

Copilot for Xcode supports custom agents and instruction files but does not document skills support yet. The agent is written to read the skills' reference files directly from `.github/skills/`, which is why a **project install** is the way to use this in Xcode.

## Requirements

- macOS with bash (default shell on macOS is fine; the script runs with `/usr/bin/env bash`).
- One or more of:
  - VS Code with GitHub Copilot Chat (current release)
  - GitHub Copilot CLI
  - Copilot for Xcode 0.48.0 or later (custom agents are generally available from 0.48.0)
- A Copilot plan that includes agent mode.

## Step 1: Manual install (optional)

Skip this if you used the one-line install. The personal install symlinks back to this folder, so clone it somewhere permanent rather than a temp or Downloads folder:

```bash
mkdir -p ~/Developer && cd ~/Developer
git clone https://github.com/sahinraj/ios-swift-master-copilot.git
cd ios-swift-master-copilot
./install.sh verify
```

`verify` should report the package as valid with 9 skills and 27 reference files. You can also download the zip from the [latest release](https://github.com/sahinraj/ios-swift-master-copilot/releases/latest), unzip it in the same place and run the same command.

## Step 2A: Personal install (VS Code and Copilot CLI, all projects)

```bash
./install.sh personal
```

This creates:
- `~/.copilot/skills/<skill>` for each of the nine skills (symlinks)
- `~/.copilot/agents/ios-swift-master.agent.md` (symlink)
- `~/.copilot/skills/ios-playbook` and `~/.copilot/agents/ios-playbook.agent.md`, the iOS Agent Playbook (symlinks)

Options:
- `--claude` also links into `~/.claude/skills` and `~/.claude/agents` so Claude Code picks up the same skills.
- `--copy` copies instead of symlinking, if a tool will not follow symlinks.
- `--force` replaces a file, folder or symlink that you made or edited yourself (the old one is backed up with a timestamp). Without it, the install stops before changing anything and lists what is in the way.
- `--no-playbook` leaves out the iOS Agent Playbook. A Playbook you already installed yourself, or with its own installer, is kept as it is.

Because it's a symlink, editing files in `~/Developer/ios-swift-master-copilot` updates every tool at once.

### Verify in VS Code
1. Restart VS Code.
2. Open the Chat view and switch to Agent mode.
3. Type `/skills` and confirm the nine skills are listed, from `swift-language` to `ios-testing-debugging`, along with `ios-playbook`.
4. Type `/agents` (or open the agent dropdown) and confirm "iOS Swift Master" and "iOS Playbook" are listed.
5. If something is missing, right-click in the Chat view, select **Diagnostics**, and look for load errors.

### Verify in Copilot CLI
```text
copilot
/skills reload
/skills info swiftui
/agent
```

## Step 2B: Project install (required for Copilot for Xcode, recommended for teams)

```bash
./install.sh project ~/path/to/YourApp
```

This copies into the repo:
- `.github/skills/<skill>/` for each of the nine skills
- `.github/agents/ios-swift-master.agent.md`
- `.github/skills/ios-playbook/` and `.github/agents/ios-playbook.agent.md`, the iOS Agent Playbook (leave them out with `--no-playbook`)
- `.github/instructions/swift.instructions.md`
- `.github/copilot-instructions.md` (a marked block is appended; your existing content is preserved)

Files are copied rather than linked, so they can be committed and so Xcode's sandbox can read them.

### Use it in Copilot for Xcode
1. Update Copilot for Xcode to 0.48.0 or later (menu bar icon, Check for Updates).
2. Open the project folder in Xcode. Make sure Copilot for Xcode has permission to read the workspace.
3. Open Copilot Chat, switch to **Agent** mode.
4. Open the agent dropdown at the bottom of the chat and pick **iOS Swift Master**.
5. If it does not appear, open `.github/agents/ios-swift-master.agent.md` in Xcode once, then check the dropdown again. This is a known Copilot for Xcode bug.
6. Optional: in Copilot for Xcode **Settings > Advanced > Custom Instructions**, paste the contents of `instructions/swift.instructions.md` (without the frontmatter) to apply the rules in every workspace.

### Commit for your team
```bash
cd ~/path/to/YourApp
git add .github
git commit -m "Add iOS Swift Master Copilot skill, agent and instructions"
```
Teammates get the agent in VS Code and Xcode, and Copilot cloud agent and Copilot code review pick up the skills from `.github/skills`.

## Step 2C: Claude Code

Install it as a plugin. In Claude Code, run:

```
/plugin marketplace add sahinraj/ios-swift-master-copilot
/plugin install ios-swift-master@ios-swift-master
```

The plugin holds the nine Swift skills. The same marketplace also lists the [iOS Agent Playbook](https://github.com/sahinraj/ios-agent-playbook), the planning and verification process that pairs with them:

```
/plugin install ios-playbook@ios-swift-master
```

To share the skills with everyone who opens a repo in Claude Code, add `--claude` to the project install. It also copies them into `.claude/skills/`, ready to commit:

```bash
./install.sh project ~/path/to/YourApp --claude
```

Use one or the other, not both, so Claude Code doesn't load two copies of the skills. The Copilot custom agent isn't part of the plugin; in Claude Code each skill loads on its own when a prompt matches.

## Step 3: Try it

Good first prompts:
- `/swiftui review ScheduleView.swift for performance and identity problems`
- `Migrate this target to Swift 6 language mode with MainActor default isolation. Plan first.`
- `Add drag to reorder to this LazyVGrid on iOS 27 with a fallback for iOS 18.`
- `Write Swift Testing tests for FuelCalculator including parameterized edge cases.`
- `Convert this ObservableObject view model to @Observable and fix the @State init error from Xcode 27.`
- `Add a VersionedSchema migration that makes tripNumber unique and dedupes existing rows.`
- With the agent selected: `Review this PR diff using the code review checklist.`

## Optional: add Apple's official Xcode 27 skills

Xcode 27.3 includes 15 built-in Apple skills, including SwiftUI Specialist and What’s New in SwiftUI. Use `xcrun agent skills export` to inspect the installed set.

```bash
xcrun agent skills export --help      # see the available options first
```

Export them, then place each exported skill folder in `~/.copilot/skills/` (and `~/.claude/skills/` if you use Claude Code). Each folder's name must match the `name:` in its `SKILL.md`.

## Updating

```bash
curl -fsSL https://sahinraj.github.io/ios-swift-master-copilot/install.sh | bash          # one-line install: pulls the latest and re-links
cd ~/Developer/ios-swift-master-copilot && git pull && ./install.sh personal   # manual install
./install.sh project ~/path/to/YourApp   # re-copies, updates the managed block
```

In Claude Code, run `/plugin marketplace update ios-swift-master`.

An update keeps every file you added to an installed skill folder. If you edited a file that the installer copied, it stops and names the file; `--force` replaces it and keeps your version as a backup.

## Benchmark

`evals/` holds twenty real Swift tasks (Observation migration and tracking, Sendable fixes, SwiftData migrations, Swift Testing, navigation, Keychain, accessibility, iPhone Duo layout, the Xcode 27 `@State` and `ContentBuilder` changes, Swift Testing UI tests, StoreKit 2 entitlements, Xcode Cloud scripts and more), each with checks for current APIs it should use and outdated ones it should avoid. Run the prompts with and without the skill through Claude Code or Copilot CLI, then compare:

```bash
evals/run.sh baseline   --agent copilot --without-skill
evals/run.sh with-skill --agent copilot --with-skill
evals/score.sh evals/results/baseline evals/results/with-skill
```

On a Mac, `evals/compile.sh evals/results/with-skill` also type-checks the Swift in each answer.

See [evals/README.md](evals/README.md) for how to run it and add tasks.

## Uninstalling

```bash
./install.sh uninstall-personal
./install.sh uninstall-project ~/path/to/YourApp
```
In Claude Code, run `/plugin uninstall ios-swift-master@ios-swift-master`.
Only files created by this installer are removed. Files you added or edited stay, and so does your own content in `copilot-instructions.md`.

## Customizing

- **Tighten the triggers**: edit `description` in a skill's `SKILL.md` (max 1024 characters). Each skill loads based on this text.
- **Hide from the slash menu** but keep auto-loading: add `user-invocable: false` to the `SKILL.md` frontmatter.
- **Manual only**: add `disable-model-invocation: true`.
- **Restrict agent tools**: add a `tools:` list to the agent frontmatter (for example a read-only review agent). Leaving it out gives the agent all available tools.
- **Pin a model**: add `model: ['<model name from your picker>']` to the agent frontmatter. An array tries each model in order.
- **Team-specific rules**: add a new file under the matching skill's `references/` and a row in its `SKILL.md` routing table.

In a project install these are edits to copied files, so the next update asks for `--force` and backs up each file you edited. Copy your changes back in from the backup.

## Troubleshooting

| Problem | Fix |
|---|---|
| Skill not listed in VS Code | Each folder name must match the `name:` in its `SKILL.md`, lowercase with hyphens. Run `./install.sh verify`. Check Chat Diagnostics. |
| Skill listed but never used | Invoke it by name, like `/swiftui`, or mention Swift, SwiftUI or SwiftData explicitly. Make sure you are in Agent mode. |
| Agent missing in Xcode | Update Copilot for Xcode, confirm `.github/agents/` exists in the opened folder, open the agent file once in Xcode. |
| Xcode agent ignores references | The workspace root must be the repo root that contains `.github/`. Grant Copilot for Xcode folder access. |
| Symlinked skill not found | Use `./install.sh personal --copy`. |
| "already exists and was not installed by this script, or was edited since" | Something you made or edited is in the way, and nothing was changed. Move it, or re-run with `--force` to back it up and replace it. |
| "a start marker on line N with no end marker" | The marked block in `.github/copilot-instructions.md` is incomplete, so the installer can't tell it from your text. Put back the missing `<!-- ios-swift-master:end -->` line, or delete the leftover marker, then run it again. |
| Old `ios-swift-master` skill still listed after upgrading to 2.0.0 | Run the install again; it removes the old single skill if it put it there. `./install.sh verify` warns if one is left. |
| VS Code Agent Host sessions do not see user agents | Agent Host reads `~/.copilot/agents` and `~/.copilot/skills`, which is exactly where this installer puts them. Restart the session. |

## Sources

- The Swift Programming Language: https://docs.swift.org/latest/documentation/the-swift-programming-language/
- Swift docs: https://docs.swift.org/latest/documentation/
- SwiftUI: https://developer.apple.com/documentation/swiftui
- SwiftData: https://developer.apple.com/documentation/swiftdata
- WWDC26 What's new in SwiftUI: https://developer.apple.com/videos/play/wwdc2026/269/
- WWDC26 What's new in SwiftData: https://developer.apple.com/videos/play/wwdc2026/274/
- Swift 6.3 release: https://www.swift.org/blog/swift-6.3-released/
- VS Code Agent Skills: https://code.visualstudio.com/docs/agent-customization/agent-skills
- VS Code custom agents: https://code.visualstudio.com/docs/agent-customization/custom-agents
- Copilot CLI skills: https://docs.github.com/en/copilot/how-tos/copilot-cli/customize-copilot/add-skills
- Copilot for Xcode changelog: https://github.com/github/CopilotForXcode/blob/main/CHANGELOG.md

The reference files are original condensed guidance written from these sources. Verify exact API signatures in Xcode Quick Help when something new does not compile, since some 2027 APIs may still shift between SDK releases.

## Contributing and license

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the validation steps and source requirements. This project is available under the [MIT License](LICENSE).
