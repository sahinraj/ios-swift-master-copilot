#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_file() {
  [[ -f "$1" ]] || fail "missing file: $1"
}

assert_absent() {
  [[ ! -e "$1" && ! -L "$1" ]] || fail "expected path to be absent: $1"
}

HOME="$TEST_ROOT/home"
export HOME
mkdir -p "$HOME"

SKILLS=()
for d in "$ROOT"/skills/*/; do SKILLS+=("$(basename "$d")"); done
[[ ${#SKILLS[@]} -eq 9 ]] || fail "expected 9 skills, found ${#SKILLS[@]}"

# assert_skills <dir>: every skill is there; assert_no_skills <dir>: none are.
assert_skills() { local s; for s in "${SKILLS[@]}"; do assert_file "$1/$s/SKILL.md"; done; }
assert_no_skills() { local s; for s in "${SKILLS[@]}"; do assert_absent "$1/$s"; done; }

# assert_playbook <skills-dir> <agents-dir>; assert_no_playbook: the same, absent.
assert_playbook() { assert_file "$1/ios-playbook/SKILL.md"; assert_file "$1/ios-playbook/scripts/diff-audit.sh"; [[ -z "${2:-}" ]] || assert_file "$2/ios-playbook.agent.md"; }
assert_no_playbook() { assert_absent "$1/ios-playbook"; [[ -z "${2:-}" ]] || assert_absent "$2/ios-playbook.agent.md"; }

grep -q "9 skills, 27 reference files" <<<"$("$ROOT/install.sh" verify)" || fail "verify did not report 9 skills and 27 references"

project="$TEST_ROOT/sample-project"
mkdir -p "$project/.github"
printf '# Existing project guidance\n' > "$project/.github/copilot-instructions.md"

"$ROOT/install.sh" project "$project" >/dev/null
"$ROOT/install.sh" project "$project" >/dev/null

assert_skills "$project/.github/skills"
assert_file "$project/.github/skills/swiftui/references/swiftui-performance-identity.md"
assert_file "$project/.github/agents/ios-swift-master.agent.md"
assert_file "$project/.github/instructions/swift.instructions.md"
assert_playbook "$project/.github/skills" "$project/.github/agents"
[[ -x "$project/.github/skills/ios-playbook/scripts/project-facts.sh" ]] || fail "Playbook scripts lost their execute bit"

block_count="$(grep -c '<!-- ios-swift-master:start -->' "$project/.github/copilot-instructions.md")"
[[ "$block_count" == 1 ]] || fail "managed block should occur once, found $block_count"
grep -q '# Existing project guidance' "$project/.github/copilot-instructions.md" || fail "existing project guidance was not preserved"

"$ROOT/install.sh" uninstall-project "$project" >/dev/null
assert_no_skills "$project/.github/skills"
assert_absent "$project/.github/agents/ios-swift-master.agent.md"
assert_no_playbook "$project/.github/skills" "$project/.github/agents"
assert_absent "$project/.github/instructions/swift.instructions.md"
grep -q '# Existing project guidance' "$project/.github/copilot-instructions.md" || fail "uninstall removed existing project guidance"
assert_absent "$project/.claude"

# Upgrading from 1.x: the old single skill goes if this script installed it. The package used here
# is a copy whose list of files shipped by older versions also has the stand-in for the old skill.
package="$TEST_ROOT/package"
mkdir -p "$package"
cp -R "$ROOT/install.sh" "$ROOT/skills" "$ROOT/agents" "$ROOT/instructions" "$ROOT/playbook" "$ROOT/scripts" "$package/"
printf '%s skills/ios-swift-master/SKILL.md\n' "$(printf 'old\n' | cksum)" >> "$package/scripts/legacy-files.txt"
upgrade="$TEST_ROOT/upgrade-project"
mkdir -p "$upgrade/.github/skills/ios-swift-master"
printf '1.3.4\n' > "$upgrade/.github/skills/ios-swift-master/.ios-swift-master-managed"
printf 'old\n' > "$upgrade/.github/skills/ios-swift-master/SKILL.md"
"$package/install.sh" project "$upgrade" >/dev/null
assert_absent "$upgrade/.github/skills/ios-swift-master"
assert_skills "$upgrade/.github/skills"

# An old skill folder the user made is left alone, with a warning.
kept="$TEST_ROOT/kept-project"
mkdir -p "$kept/.github/skills/ios-swift-master"
printf 'mine\n' > "$kept/.github/skills/ios-swift-master/SKILL.md"
"$ROOT/install.sh" project "$kept" 2>"$TEST_ROOT/kept.err" >/dev/null
assert_file "$kept/.github/skills/ios-swift-master/SKILL.md"
grep -q "Left $kept/.github/skills/ios-swift-master in place" "$TEST_ROOT/kept.err" || fail "no warning about the user's old skill folder"
grep -q "Old single skill still present" <<<"$("$ROOT/install.sh" verify "$kept" 2>&1)" || fail "verify did not warn about the old skill"

claude_project="$TEST_ROOT/claude-project"
mkdir -p "$claude_project/.claude/skills/other-skill"
printf 'keep me\n' > "$claude_project/.claude/skills/other-skill/SKILL.md"
"$ROOT/install.sh" project "$claude_project" --claude >/dev/null
"$ROOT/install.sh" project "$claude_project" --claude >/dev/null
assert_skills "$claude_project/.claude/skills"
assert_file "$claude_project/.claude/skills/swiftdata/.ios-swift-master-managed"
assert_skills "$claude_project/.github/skills"
grep -q "Found $claude_project/.claude/skills/swiftdata/SKILL.md" <<<"$("$ROOT/install.sh" verify "$claude_project")" || fail "verify did not report the Claude Code project skills"
"$ROOT/install.sh" uninstall-project "$claude_project" >/dev/null
assert_no_skills "$claude_project/.claude/skills"
assert_file "$claude_project/.claude/skills/other-skill/SKILL.md"

unmanaged="$TEST_ROOT/unmanaged-project"
mkdir -p "$unmanaged/.claude/skills/swiftui"
printf 'hand written\n' > "$unmanaged/.claude/skills/swiftui/notes.txt"
if "$ROOT/install.sh" project "$unmanaged" --claude >/dev/null 2>&1; then
  fail "project --claude replaced a folder it did not install"
fi
assert_file "$unmanaged/.claude/skills/swiftui/notes.txt"

# The Playbook: --claude copies the skill, --no-playbook leaves it out,
# and a Playbook the user installed another way is kept on install and uninstall.
"$ROOT/install.sh" project "$claude_project" --claude >/dev/null
assert_playbook "$claude_project/.github/skills" "$claude_project/.github/agents"
assert_playbook "$claude_project/.claude/skills"
"$ROOT/install.sh" uninstall-project "$claude_project" >/dev/null
assert_no_playbook "$claude_project/.claude/skills"
assert_no_playbook "$claude_project/.github/skills" "$claude_project/.github/agents"

no_playbook="$TEST_ROOT/no-playbook-project"
mkdir -p "$no_playbook"
"$ROOT/install.sh" project "$no_playbook" --no-playbook >/dev/null
assert_skills "$no_playbook/.github/skills"
assert_no_playbook "$no_playbook/.github/skills" "$no_playbook/.github/agents"

own_playbook="$TEST_ROOT/own-playbook-project"
mkdir -p "$own_playbook/.github/skills/ios-playbook" "$own_playbook/.github/agents"
printf 'mine\n' > "$own_playbook/.github/skills/ios-playbook/SKILL.md"
printf 'mine\n' > "$own_playbook/.github/agents/ios-playbook.agent.md"
grep -q "Kept the iOS Playbook already at" <<<"$("$ROOT/install.sh" project "$own_playbook")" || fail "no note about the user's own Playbook"
grep -qx mine "$own_playbook/.github/skills/ios-playbook/SKILL.md" || fail "install replaced the user's own Playbook skill"
grep -qx mine "$own_playbook/.github/agents/ios-playbook.agent.md" || fail "install replaced the user's own Playbook agent"
"$ROOT/install.sh" uninstall-project "$own_playbook" >/dev/null
grep -qx mine "$own_playbook/.github/skills/ios-playbook/SKILL.md" || fail "uninstall removed the user's own Playbook skill"
grep -qx mine "$own_playbook/.github/agents/ios-playbook.agent.md" || fail "uninstall removed the user's own Playbook agent"

"$ROOT/install.sh" personal >/dev/null
assert_playbook "$HOME/.copilot/skills" "$HOME/.copilot/agents"
[[ -L "$HOME/.copilot/skills/ios-playbook" ]] || fail "personal install should link the Playbook skill"
"$ROOT/install.sh" uninstall-personal >/dev/null
assert_no_playbook "$HOME/.copilot/skills" "$HOME/.copilot/agents"

# Personal upgrade from a 1.x symlink, then copy mode, then uninstall.
mkdir -p "$HOME/.copilot/skills"
ln -s "$ROOT/skills/ios-swift-master" "$HOME/.copilot/skills/ios-swift-master"
"$ROOT/install.sh" personal >/dev/null
assert_absent "$HOME/.copilot/skills/ios-swift-master"
[[ -L "$HOME/.copilot/skills/swiftui" ]] || fail "personal install should link each skill"
assert_skills "$HOME/.copilot/skills"

"$ROOT/install.sh" personal --copy --claude >/dev/null
assert_skills "$HOME/.copilot/skills"
[[ ! -L "$HOME/.copilot/skills/swiftui" ]] || fail "--copy should replace the links with copies"
assert_file "$HOME/.copilot/agents/ios-swift-master.agent.md"
assert_skills "$HOME/.claude/skills"
assert_file "$HOME/.claude/agents/ios-swift-master.agent.md"
assert_playbook "$HOME/.claude/skills" "$HOME/.claude/agents"
[[ ! -L "$HOME/.copilot/agents/ios-playbook.agent.md" ]] || fail "--copy should replace the Playbook agent link with a copy"

"$ROOT/install.sh" uninstall-personal >/dev/null
assert_no_playbook "$HOME/.copilot/skills" "$HOME/.copilot/agents"
assert_no_playbook "$HOME/.claude/skills" "$HOME/.claude/agents"
assert_no_skills "$HOME/.copilot/skills"
assert_absent "$HOME/.copilot/agents/ios-swift-master.agent.md"
assert_no_skills "$HOME/.claude/skills"
assert_absent "$HOME/.claude/agents/ios-swift-master.agent.md"

printf 'All installer tests passed.\n'
