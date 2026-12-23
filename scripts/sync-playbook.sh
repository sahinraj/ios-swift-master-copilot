#!/usr/bin/env bash
# Copies the iOS Agent Playbook skill and agent into playbook/, so the Copilot installer can
# install them next to the nine Swift skills.
#   scripts/sync-playbook.sh <path-to-ios-agent-playbook>
# The source is a checkout of https://github.com/sahinraj/ios-agent-playbook at the release to
# ship. Its version (from its install.sh) is written to playbook/VERSION. The skill's note on
# domain skills is rewritten to name the skills in this package.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${PLAYBOOK_DEST:-$ROOT/playbook}"
SRC="${1:-}"

fail() { printf '  [error] %s\n' "$*" >&2; exit 1; }

[[ -n "$SRC" ]] || fail "Usage: scripts/sync-playbook.sh <path-to-ios-agent-playbook>"
SRC="$(cd "$SRC" && pwd)"
[[ -f "$SRC/skills/ios-playbook/SKILL.md" ]] || fail "No skills/ios-playbook/SKILL.md in $SRC"
[[ -f "$SRC/agents/ios-playbook.agent.md" ]] || fail "No agents/ios-playbook.agent.md in $SRC"
version="$(sed -n 's/^VERSION="\([0-9][0-9.]*\).*/\1/p' "$SRC/install.sh" 2>/dev/null | head -1)"
[[ -n "$version" ]] || fail "Could not read VERSION from $SRC/install.sh"

note='This playbook is process only. For Swift, SwiftUI and SwiftData knowledge, load a domain skill if one is installed, for example the iOS Swift Master skills in this collection (`swift-language`, `swift-concurrency`, `swiftui`, `swiftdata`, `ios-testing-debugging` and the rest), or other concurrency, SwiftUI, SwiftData, testing and debugging skills. If none is installed, rely on the project'"'"'s own conventions and verify API availability against the deployment target before using anything new.'

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/skills" "$tmp/agents"
cp -R "$SRC/skills/ios-playbook" "$tmp/skills/ios-playbook"
cp "$SRC/agents/ios-playbook.agent.md" "$tmp/agents/ios-playbook.agent.md"
find "$tmp" -name '.DS_Store' -delete

skill="$tmp/skills/ios-playbook/SKILL.md"
grep -q '^This playbook is process only\.' "$skill" || fail "The domain skill note was not found in SKILL.md"
NOTE="$note" awk '
  /^This playbook is process only\./ {
    print ENVIRON["NOTE"]; print ""; print "Source and updates: https://github.com/sahinraj/ios-agent-playbook (MIT)."; next
  }
  { print }
' "$skill" > "$skill.new"
mv "$skill.new" "$skill"
printf '%s\n' "$version" > "$tmp/VERSION"

rm -rf "$DEST/skills" "$DEST/agents" "$DEST/VERSION"
mkdir -p "$DEST"
cp -R "$tmp/skills" "$tmp/agents" "$tmp/VERSION" "$DEST/"
printf '  [ok] Copied iOS Agent Playbook %s into %s\n' "$version" "${DEST#"$ROOT"/}"
