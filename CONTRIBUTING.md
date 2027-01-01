# Contributing

Contributions that improve accuracy, compatibility, or installation safety are welcome.

## Before opening a pull request

1. Keep guidance grounded in official Apple, Swift, GitHub, or Microsoft documentation.
2. Put topic-specific detail in the matching file under `skills/<skill>/references/`. A new topic goes in the skill that covers it; add a row to that skill's `SKILL.md` routing table.
3. Keep each `SKILL.md` focused on routing. Text shared by every skill lives in `rules/workflow.md`.
4. Edit the non-negotiable rules only in `rules/rules.md`, and the shared skill text only in `rules/workflow.md`, then run `scripts/sync-rules.sh`. It copies them into each skill, the agent and `swift.instructions.md`, between the generated markers. Each skill gets the "Every task" rules plus the sections named on its `<!-- rules: ... -->` line; the agent gets every rule. Rules marked `<!-- core -->` also go into `swift.instructions.md`, which is applied to every Swift file, so keep that set short. CI fails if the copies drift from the source.
5. `claude-plugin/` is the copy submitted to the Claude plugin directory, which takes only Markdown, text, JSON and images. It is built from the main files, so never edit it by hand. After any change to `skills/`, `rules/`, `.claude-plugin/plugin.json` or `LICENSE`, run `bash scripts/build-claude-plugin.sh` and commit the result. Its README is in `scripts/claude-plugin/README.md`. The directory caps text files at 500 KiB in all, and the build fails if the skills grow past that.
6. `install.sh` must never delete or replace something the user made or edited without a backup. It treats a file as its own only if it matches the package, is recorded in a `.ios-swift-master-managed` file it wrote, or is listed in `scripts/legacy-files.txt`, the checksums of what versions up to 2.1.9 installed. That list is finished: new versions record what they install. Add a case to `tests/keep_files_test.sh` for any change to what the installer removes or replaces. It must run with the bash 3.2 and BSD tools that ship with macOS.
7. Run the checks:

   ```bash
   scripts/sync-rules.sh --check
   scripts/lint.sh
   bash scripts/build-claude-plugin.sh --check
   ./install.sh verify
   for t in tests/*.sh; do bash "$t" || break; done
   ```

   `scripts/lint.sh` checks each skill's name and description length, that every reference file is in its skill's routing table, that every skill is in the agent's table and the shared skill list, that relative links resolve and that the newest version in `CHANGELOG.md` matches `install.sh`. Changes that wait for the next release go under `## Unreleased` above it.

8. Explain which SDK and toolchain versions you verified.

A scheduled workflow (`.github/workflows/watch.yml`) runs `scripts/watch.sh` every Monday. It checks every Swift Evolution proposal the skill cites and every link, and keeps one open issue, "Weekly update check", listing anything rejected, withdrawn, missing or broken. You can run it yourself with `scripts/watch.sh` (needs `jq`).

Do not include proprietary source code, credentials, personal data, or copyrighted material copied from documentation.

