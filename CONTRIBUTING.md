# Contributing

Contributions that improve accuracy, compatibility, or installation safety are welcome.

## Before opening a pull request

1. Keep guidance grounded in official Apple, Swift, GitHub, or Microsoft documentation.
2. Put topic-specific detail in the matching file under `skills/ios-swift-master/references/`.
3. Keep `SKILL.md` focused on routing and rules that apply broadly.
4. Edit the non-negotiable rules only in `rules/rules.md`, then run `scripts/sync-rules.sh`. It copies them into `SKILL.md`, the agent and `swift.instructions.md`, between the generated-rules markers. Rules marked `<!-- core -->` also go into `swift.instructions.md`, which is applied to every Swift file, so keep that set short. CI fails if the copies drift from the source.
5. Run the checks:

   ```bash
   scripts/sync-rules.sh --check
   ./install.sh verify
   bash tests/install_test.sh
   bash tests/sync_rules_test.sh
   ```

6. Explain which SDK and toolchain versions you verified.

Do not include proprietary source code, credentials, personal data, or copyrighted material copied from documentation.

