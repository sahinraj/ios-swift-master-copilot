# Benchmark

A small, honest way to check whether the skill actually changes what your coding agent writes.

Each folder in `tasks/` has:

- `prompt.md`: the exact prompt to paste into the agent.
- `checks.txt`: what a good answer's code should contain (`+`) and must avoid (`-`), as extended regexes with a tab and a reason after each.

The scorer only looks inside fenced code blocks, so an answer that explains "don't use `ObservableObject` anymore" isn't penalized for naming it.

## Running it

### Automatic (Claude Code or Copilot CLI)

`run.sh` sends every prompt to the agent without a chat window, each in a new empty folder, and saves the answers:

```bash
evals/run.sh baseline   --agent copilot --without-skill --model <model>
evals/run.sh with-skill --agent copilot --with-skill    --model <model>
evals/score.sh evals/results/baseline evals/results/with-skill
```

Use `--agent claude` for Claude Code. For `--with-skill`, each folder gets a copy of all nine skills as project skills. For `--without-skill` the folder is empty, Claude Code runs with skills turned off, and a Copilot run stops if the skill is still installed in `~/.copilot/skills` (run `./install.sh uninstall-personal` first). Saved answers are skipped, so if a task fails, run the same command again. `--tasks 13,17` runs a few tasks, `--redo` runs them again, and `--cmd '<command>'` works with any other agent: it gets the prompt on stdin and prints the answer.

Use the same model for both runs and note which one, so the comparison is fair.

### Type-check the code (on a Mac)

```bash
VERBOSE=1 evals/compile.sh evals/results/with-skill
```

`compile.sh` joins each answer's Swift blocks and runs `swiftc -typecheck` against the iOS Simulator SDK. Many answers are fragments that use the reader's own types, so treat a "no" as a reason to read that answer, not as a fail. Without Xcode it skips.

### By hand (any chat window)

The collector copies each prompt to your clipboard and saves each reply for you. It uses `pbcopy`/`pbpaste` on macOS and `wl-copy`, `xclip` or `xsel` on Linux.

```bash
evals/collect.sh baseline      # run with the skill uninstalled
evals/collect.sh with-skill    # run with the skill installed and the iOS Swift Master agent picked
evals/score.sh evals/results/baseline evals/results/with-skill
```

For every task: paste the prompt into a **new** Copilot chat, copy the full reply, press Enter. It catches an empty clipboard or a clipboard that still holds the prompt, skips tasks already saved, and `q` stops so you can pick up later. Tasks you skip with `s` are listed at the end. Use `--redo` to redo a run.

To take the skill out for the baseline and put it back after, use the installer. This also removes the `~/.claude` copies if you installed with `--claude`:

```bash
./install.sh uninstall-personal   # before the baseline run
./install.sh personal             # before the with-skill run (add --claude if you use Claude Code)
```

If you installed into a repository instead, use `./install.sh uninstall-project <path>` and `./install.sh project <path>`.

Restart VS Code after each change. Use the same model for both runs and note which one, so the comparison is fair.

`VERBOSE=1 evals/score.sh evals/results/with-skill` prints each missed check. The output is a Markdown table you can paste into a README, a PR or a post.

## Adding a task

Create `tasks/NN-short-name/` with `prompt.md` and `checks.txt`. Keep checks about things that are clearly right or wrong on current SDKs, not style. Then run `bash tests/evals_test.sh` to check the format.

Pattern checks are a floor, not a full grade. They catch outdated APIs and missing essentials, but they don't compile the code. Read the answers too.
