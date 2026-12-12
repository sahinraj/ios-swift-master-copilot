#!/usr/bin/env bash
# Walks you through the benchmark prompts and saves each Copilot reply.
#
#   evals/collect.sh <run-name> [--redo]
#
# For each task it copies the prompt to your clipboard. Paste it into a new
# Copilot chat, copy the full reply, then press Enter here to save it as
# evals/results/<run-name>/<task-id>.md. Tasks already saved are skipped
# unless you pass --redo, so you can quit and pick up where you left off.
#
# Uses pbcopy/pbpaste on macOS, or wl-copy, xclip or xsel on Linux.
# Set CLIP_COPY and CLIP_PASTE to use something else.

set -euo pipefail

EVALS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INPUT="${COLLECT_INPUT:-/dev/tty}"

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }
die() { printf '%s\n' "$*" >&2; exit 1; }

[[ $# -ge 1 && $# -le 2 && "$1" != -* ]] || usage
run="$1"
redo=0
case "${2:-}" in
  "") ;;
  --redo) redo=1 ;;
  *) die "Unknown option '$2'. The only option is --redo." ;;
esac
[[ "$run" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] ||
  die "Run name '$run' must be letters, digits, '.', '_' or '-' (for example: baseline, with-skill)."

if [[ -z "${CLIP_COPY:-}" || -z "${CLIP_PASTE:-}" ]]; then
  if command -v pbcopy >/dev/null 2>&1; then
    CLIP_COPY="${CLIP_COPY:-pbcopy}"; CLIP_PASTE="${CLIP_PASTE:-pbpaste}"
  elif [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v wl-copy >/dev/null 2>&1; then
    CLIP_COPY="${CLIP_COPY:-wl-copy}"; CLIP_PASTE="${CLIP_PASTE:-wl-paste --no-newline}"
  elif command -v xclip >/dev/null 2>&1; then
    CLIP_COPY="${CLIP_COPY:-xclip -selection clipboard}"; CLIP_PASTE="${CLIP_PASTE:-xclip -selection clipboard -o}"
  elif command -v xsel >/dev/null 2>&1; then
    CLIP_COPY="${CLIP_COPY:-xsel --clipboard --input}"; CLIP_PASTE="${CLIP_PASTE:-xsel --clipboard --output}"
  fi
fi
for tool in "${CLIP_COPY:-}" "${CLIP_PASTE:-}"; do
  if [[ -z "$tool" ]] || ! command -v "${tool%% *}" >/dev/null 2>&1; then
    die "No clipboard tool found. Install pbcopy, wl-copy, xclip or xsel, or set CLIP_COPY and CLIP_PASTE."
  fi
done

shopt -s nullglob
tasks=("$EVALS_DIR"/tasks/*/)
shopt -u nullglob
total=${#tasks[@]}
[[ $total -gt 0 ]] || die "No tasks found in $EVALS_DIR/tasks."

out_dir="$EVALS_DIR/results/$run"
mkdir -p "$out_dir"
exec 3<"$INPUT"

n=0
skipped=()
for task_dir in "${tasks[@]}"; do
  n=$((n + 1))
  id="$(basename "$task_dir")"
  dest="$out_dir/$id.md"
  if [[ -s "$dest" && $redo -eq 0 ]]; then
    printf '[%d/%d] %s already saved, skipping\n' "$n" "$total" "$id"
    continue
  fi

  prompt="$(cat "$task_dir/prompt.md")"
  printf '%s' "$prompt" | $CLIP_COPY
  printf '\n[%d/%d] %s\n' "$n" "$total" "$id"
  printf '  Prompt copied. Paste it into a NEW Copilot chat.\n'

  while true; do
    printf '  Copy the full reply, then press Enter (s = skip, q = quit): '
    read -r -u 3 answer || answer=q
    case "$answer" in
      q) printf '\nStopped. Run the same command again to continue.\n'; exit 0 ;;
      s) printf '  Skipped.\n'; skipped+=("$id"); break ;;
    esac
    reply="$($CLIP_PASTE)"
    if [[ -z "${reply//[[:space:]]/}" ]]; then
      printf '  Clipboard is empty. Copy the reply first.\n'
    elif [[ "$reply" == "$prompt" ]]; then
      printf '  Clipboard still holds the prompt. Copy the reply first.\n'
    else
      printf '%s\n' "$reply" >"$dest.tmp"
      mv "$dest.tmp" "$dest"
      printf '  Saved %s\n' "${dest#"$EVALS_DIR"/}"
      break
    fi
  done
done

if [[ ${#skipped[@]} -gt 0 ]]; then
  printf '\n%d task(s) skipped: %s\n' "${#skipped[@]}" "${skipped[*]}"
  printf 'Run the same command again to fill them in. Skipped tasks score as missing.\n'
fi
printf '\nDone with %s. Score it with:\n  evals/score.sh %s\n' "$run" "${out_dir#"$PWD"/}"
