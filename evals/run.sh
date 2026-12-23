#!/usr/bin/env bash
# Runs every benchmark prompt through a coding agent without a chat window
# and saves each answer for score.sh.
#
#   evals/run.sh <run-name> --agent claude|copilot --with-skill|--without-skill [options]
#   evals/run.sh <run-name> --cmd '<shell command>' --with-skill|--without-skill [options]
#
# Options:
#   --model <name>     pass a model to the agent (use the same one for both runs)
#   --tasks 01,05,17   run only these task numbers or ids
#   --redo             run tasks again even if an answer is already saved
#
# Each prompt runs in a new, empty temporary folder. For --with-skill the
# folder gets a copy of the skill in .claude/skills and .github/skills, so the
# agent finds it as a project skill. --without-skill leaves the folder empty and,
# for Claude Code, also turns skills off.
#
# A --cmd command gets the prompt on stdin and these variables:
#   EVAL_PROMPT_FILE  EVAL_TASK  EVAL_CONDITION (with|without)  EVAL_WORKDIR  EVAL_MODEL
# Whatever it prints on stdout is saved as the answer.
#
# Answers go to evals/results/<run-name>/<task-id>.md. EVAL_TIMEOUT sets the
# seconds allowed per task (default 600) when a timeout command is installed.

set -euo pipefail

EVALS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$EVALS_DIR/.." && pwd)"
TASKS_DIR="$EVALS_DIR/tasks"
SKILLS_DIR="$ROOT/skills"
RESULTS_DIR="${EVAL_RESULTS_DIR:-$EVALS_DIR/results}"
CLAUDE_BIN="${EVAL_CLAUDE_BIN:-claude}"
COPILOT_BIN="${EVAL_COPILOT_BIN:-copilot}"
COPILOT_SKILLS_HOME="${COPILOT_HOME:-$HOME/.copilot}/skills"
TIMEOUT_SECONDS="${EVAL_TIMEOUT:-600}"

usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ $# -ge 1 ]] || usage
case "$1" in -h|--help|help) usage ;; esac
run_name="$1"; shift
[[ "$run_name" =~ ^[A-Za-z0-9._-]+$ ]] || die "run name may use letters, digits, dot, dash and underscore only"

agent="" cmd="" condition="" model="" only="" redo=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --agent) agent="${2:-}"; shift 2 ;;
    --cmd) cmd="${2:-}"; shift 2 ;;
    --with-skill) condition="with"; shift ;;
    --without-skill) condition="without"; shift ;;
    --model) model="${2:-}"; shift 2 ;;
    --tasks) only="${2:-}"; shift 2 ;;
    --redo) redo=1; shift ;;
    *) die "unknown option: $1" ;;
  esac
done

[[ -n "$condition" ]] || die "say --with-skill or --without-skill, so a run is never labeled wrong"
if [[ -n "$cmd" && -n "$agent" ]]; then die "use --agent or --cmd, not both"; fi
[[ -n "$cmd" || -n "$agent" ]] || die "say which agent: --agent claude, --agent copilot or --cmd '<command>'"
case "$agent" in
  ""|claude|copilot) ;;
  *) die "unknown agent: $agent (use claude, copilot or --cmd)" ;;
esac

if [[ "$agent" == "claude" ]]; then
  command -v "$CLAUDE_BIN" >/dev/null || die "Claude Code is not installed ($CLAUDE_BIN not found)"
fi
if [[ "$agent" == "copilot" ]]; then
  command -v "$COPILOT_BIN" >/dev/null || die "Copilot CLI is not installed ($COPILOT_BIN not found)"
  installed=""
  for d in "$SKILLS_DIR"/*/ ios-swift-master; do
    s="$(basename "$d")"
    [[ -e "$COPILOT_SKILLS_HOME/$s" ]] && { installed="$s"; break; }
  done
  if [[ "$condition" == "without" && -n "$installed" && "${EVAL_ALLOW_PERSONAL:-}" != "1" ]]; then
    die "the $installed skill is installed in $COPILOT_SKILLS_HOME, so a baseline run would still see it. Run ./install.sh uninstall-personal first (or set EVAL_ALLOW_PERSONAL=1)."
  fi
fi

timeout_cmd=()
if command -v timeout >/dev/null; then timeout_cmd=(timeout "$TIMEOUT_SECONDS")
elif command -v gtimeout >/dev/null; then timeout_cmd=(gtimeout "$TIMEOUT_SECONDS")
fi

wanted() {
  local id="$1" item
  [[ -z "$only" ]] && return 0
  IFS=',' read -r -a items <<<"$only"
  for item in "${items[@]}"; do
    [[ "$id" == "$item" || "$id" == "$item"-* ]] && return 0
  done
  return 1
}

# run_agent <workdir> <prompt-file> <task-id> -> answer on stdout
run_agent() {
  local workdir="$1" prompt_file="$2" task="$3" prompt
  prompt="$(cat "$prompt_file")"
  if [[ -n "$cmd" ]]; then
    (cd "$workdir" && EVAL_PROMPT_FILE="$prompt_file" EVAL_TASK="$task" EVAL_CONDITION="$condition" \
      EVAL_WORKDIR="$workdir" EVAL_MODEL="$model" ${timeout_cmd[@]+"${timeout_cmd[@]}"} bash -c "$cmd" <"$prompt_file")
    return
  fi
  local args=()
  if [[ "$agent" == "claude" ]]; then
    args=(-p "$prompt" --output-format text)
    if [[ "$condition" == "with" ]]; then
      args+=(--tools "Skill,Read,Glob,Grep")
    else
      args+=(--disable-slash-commands --tools "")
    fi
    [[ -n "$model" ]] && args+=(--model "$model")
    (cd "$workdir" && ${timeout_cmd[@]+"${timeout_cmd[@]}"} "$CLAUDE_BIN" "${args[@]}" </dev/null)
  else
    args=(-p "$prompt" -s --no-ask-user)
    [[ -n "$model" ]] && args+=(--model "$model")
    (cd "$workdir" && ${timeout_cmd[@]+"${timeout_cmd[@]}"} "$COPILOT_BIN" "${args[@]}" </dev/null)
  fi
}

out_dir="$RESULTS_DIR/$run_name"
mkdir -p "$out_dir"
work_root="$(mktemp -d)"
trap 'rm -rf "$work_root"' EXIT

ran=0 skipped=0 failed=0 failed_ids=()
for task_dir in "$TASKS_DIR"/*/; do
  id="$(basename "$task_dir")"
  wanted "$id" || continue
  answer="$out_dir/$id.md"
  if [[ -s "$answer" && "$redo" -eq 0 ]]; then
    skipped=$((skipped + 1))
    continue
  fi
  workdir="$work_root/$id"
  mkdir -p "$workdir"
  if [[ "$condition" == "with" ]]; then
    mkdir -p "$workdir/.claude/skills" "$workdir/.github/skills"
    for d in "$SKILLS_DIR"/*/; do
      cp -R "${d%/}" "$workdir/.claude/skills/"
      cp -R "${d%/}" "$workdir/.github/skills/"
    done
  fi
  printf '%s ... ' "$id"
  tmp="$work_root/$id.answer"
  if run_agent "$workdir" "$task_dir/prompt.md" "$id" >"$tmp" 2>"$work_root/$id.err" && [[ -n "$(tr -d '[:space:]' <"$tmp")" ]]; then
    mv "$tmp" "$answer"
    ran=$((ran + 1))
    printf 'saved\n'
  else
    failed=$((failed + 1))
    failed_ids+=("$id")
    printf 'failed\n'
    sed -n '1,5p' "$work_root/$id.err" | sed 's/^/    /' >&2
  fi
done

printf '\n%d saved, %d already saved, %d failed in %s\n' "$ran" "$skipped" "$failed" "$out_dir"
if [[ "$failed" -gt 0 ]]; then
  printf 'Failed: %s\nRun the same command again to retry only those.\n' "${failed_ids[*]}"
  exit 1
fi
printf 'Next: evals/score.sh %s\n' "$out_dir"
