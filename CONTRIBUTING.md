# Contributing

Contributions that improve accuracy, compatibility, or installation safety are welcome.

## Before opening a pull request

1. Keep guidance grounded in official Apple, Swift, GitHub, or Microsoft documentation.
2. Put topic-specific detail in the matching file under `skills/<skill>/references/`. A new topic goes in the skill that covers it; add a row to that skill's `SKILL.md` routing table.
3. Keep each `SKILL.md` focused on routing. Text shared by every skill lives in `rules/workflow.md`.
4. Edit the non-negotiable rules only in `rules/rules.md`, and the shared skill text only in `rules/workflow.md`, then run `scripts/sync-rules.sh`. It copies them into each skill, the agent and `swift.instructions.md`, between the generated markers. Each skill gets the "Every task" rules plus the sections named on its `<!-- rules: ... -->` line; the agent gets every rule. Rules marked `<!-- core -->` also go into `swift.instructions.md`, which is applied to every Swift file, so keep that set short. CI fails if the copies drift from the source.
5. Run the checks:

   ```bash
   scripts/sync-rules.sh --check
   scripts/lint.sh
   ./install.sh verify
   for t in tests/*.sh; do bash "$t" || break; done
   ```

   `scripts/lint.sh` checks each skill's name and description length, that every reference file is in its skill's routing table, that every skill is in the agent's table and the shared skill list, that relative links resolve and that `CHANGELOG.md` matches the version in `install.sh`.

6. Explain which SDK and toolchain versions you verified.

A scheduled workflow (`.github/workflows/watch.yml`) runs `scripts/watch.sh` every Monday. It checks every Swift Evolution proposal the skill cites and every link, and keeps one open issue, "Weekly update check", listing anything rejected, withdrawn, missing or broken. You can run it yourself with `scripts/watch.sh` (needs `jq`).

Do not include proprietary source code, credentials, personal data, or copyrighted material copied from documentation.

