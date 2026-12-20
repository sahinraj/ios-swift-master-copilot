#!/usr/bin/env bash
# Type-checks the Swift code in saved answers. A report, not a grade.
#
#   evals/compile.sh <run-dir> [<run-dir> ...]
#
# For each answer, every ```swift block is joined into one file and checked
# with swiftc -typecheck against the iOS Simulator SDK. Answers often show
# fragments that lean on the reader's own types, so a failure is a prompt to
# read the answer, not proof it is wrong. The pattern scores from score.sh stay
# the main result.
#
# Needs Xcode (xcrun). Without it the script says so and exits 0.
# EVAL_SWIFTC overrides the compiler command, EVAL_TARGET the target triple
# (default arm64-apple-ios27.0-simulator). VERBOSE=1 prints the first errors.

set -euo pipefail

VERBOSE="${VERBOSE:-0}"
TARGET="${EVAL_TARGET:-arm64-apple-ios27.0-simulator}"

[[ $# -ge 1 ]] || { sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

swiftc_cmd=()
if [[ -n "${EVAL_SWIFTC:-}" ]]; then
  read -r -a swiftc_cmd <<<"$EVAL_SWIFTC"
elif command -v xcrun >/dev/null 2>&1 && xcrun --sdk iphonesimulator --show-sdk-path >/dev/null 2>&1; then
  swiftc_cmd=(xcrun --sdk iphonesimulator swiftc -target "$TARGET")
else
  printf 'Skipped: no Xcode found (xcrun with the iOS Simulator SDK). Run this on a Mac.\n'
  exit 0
fi

# swift_blocks <answer> -> prints the code of every ```swift block
swift_blocks() {
  awk '
    /^[[:space:]]*```/ {
      if (inside) { inside = 0; next }
      lang = $0; sub(/^[[:space:]]*```[[:space:]]*/, "", lang)
      inside = 1; keep = (lang ~ /^swift/); next
    }
    inside && keep
  ' "$1"
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

for dir in "$@"; do
  [[ -d "$dir" ]] || { printf 'Not a directory: %s\n' "$dir" >&2; exit 1; }
  printf '\n### %s\n\n| Task | Swift blocks | Type-checks |\n|---|---|---|\n' "$(basename "$dir")"
  ok=0 checked=0
  for answer in "$dir"/*.md; do
    [[ -e "$answer" ]] || continue
    id="$(basename "$answer" .md)"
    file="$work/$id.swift"
    swift_blocks "$answer" >"$file"
    blocks="$(grep -cE '^[[:space:]]*```[[:space:]]*swift' "$answer" || true)"
    if [[ ! -s "$file" ]]; then
      printf '| %s | 0 | n/a |\n' "$id"
      continue
    fi
    checked=$((checked + 1))
    if "${swiftc_cmd[@]}" -typecheck "$file" >"$work/$id.log" 2>&1; then
      ok=$((ok + 1))
      printf '| %s | %s | yes |\n' "$id" "$blocks"
    else
      printf '| %s | %s | no |\n' "$id" "$blocks"
      if [[ "$VERBOSE" == "1" ]]; then
        grep -m 3 'error:' "$work/$id.log" | sed 's/^/    /' >&2 || true
      fi
    fi
  done
  printf '| **Total** | | **%d/%d** |\n' "$ok" "$checked"
done
