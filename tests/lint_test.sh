#!/usr/bin/env bash
# Tests scripts/lint.sh against a clean copy of the repository and broken copies.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

# fresh_copy <name> -> prints the path of a new copy of the package files
fresh_copy() {
  local dest="$WORK/$1"
  mkdir -p "$dest"
  (cd "$ROOT" && tar cf - --exclude=./.git --exclude=./evals/results .) | (cd "$dest" && tar xf -)
  printf '%s' "$dest"
}

lint() { LINT_ROOT="$1" bash "$ROOT/scripts/lint.sh" >"$WORK/out.log" 2>&1; }

expect_fail() {
  local dir="$1" message="$2"
  if lint "$dir"; then fail "lint passed but should fail: $message"; fi
  grep -qF "$message" "$WORK/out.log" || { cat "$WORK/out.log" >&2; fail "expected '$message' in the lint output"; }
}

clean="$(fresh_copy clean)"
lint "$clean" || { cat "$WORK/out.log" >&2; fail "lint failed on a clean copy"; }

d="$(fresh_copy long-description)"
long="$(printf 'x%.0s' {1..1030})"
sed -i.bak "s/^description: .*/description: '$long'/" "$d/skills/ios-swift-master/SKILL.md"
expect_fail "$d" "the limit is 1024"

d="$(fresh_copy bad-name)"
sed -i.bak 's/^name: ios-swift-master$/name: swift-master/' "$d/skills/ios-swift-master/SKILL.md"
expect_fail "$d" "does not match its folder"

d="$(fresh_copy unrouted)"
printf '# Extra\n' >"$d/skills/ios-swift-master/references/extra-topic.md"
expect_fail "$d" "references/extra-topic.md is not in the SKILL.md routing table"
grep -qF "references/extra-topic.md is not in the agent's knowledge table" "$WORK/out.log" || fail "missing agent routing error"

d="$(fresh_copy missing-ref)"
rm "$d/skills/ios-swift-master/references/storekit.md"
expect_fail "$d" "SKILL.md routes to missing references/storekit.md"
grep -qF "the agent routes to missing references/storekit.md" "$WORK/out.log" || fail "missing agent route error"

d="$(fresh_copy broken-link)"
printf '\nSee [the guide](docs/missing-guide.md).\n' >>"$d/README.md"
expect_fail "$d" "README.md links to missing docs/missing-guide.md"

d="$(fresh_copy changelog)"
awk '!done && /^## / { sub(/^## [^ ]*/, "## 0.0.1"); done = 1 } { print }' "$d/CHANGELOG.md" >"$d/CHANGELOG.tmp"
mv "$d/CHANGELOG.tmp" "$d/CHANGELOG.md"
expect_fail "$d" "newest CHANGELOG heading is '0.0.1'"

d="$(fresh_copy no-applyto)"
sed -i.bak '/^applyTo:/d' "$d/instructions/swift.instructions.md"
expect_fail "$d" "needs applyTo"

printf 'All lint tests passed.\n'
