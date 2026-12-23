#!/usr/bin/env bash
# Checks scripts/sync-playbook.sh against a small stand-in for the ios-agent-playbook repo.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

src="$TEST_ROOT/ios-agent-playbook"
dest="$TEST_ROOT/playbook"
mkdir -p "$src/skills/ios-playbook/scripts" "$src/agents"
printf '#!/usr/bin/env bash\nVERSION="9.8.7"\n' > "$src/install.sh"
cat > "$src/skills/ios-playbook/SKILL.md" <<'MD'
---
name: ios-playbook
description: Test playbook.
---

# Playbook

This playbook is process only. Load `ios-swift-master` if it is installed.
MD
printf '#!/usr/bin/env bash\necho hi\n' > "$src/skills/ios-playbook/scripts/run.sh"
chmod +x "$src/skills/ios-playbook/scripts/run.sh"
printf -- '---\nname: iOS Playbook\ndescription: Test agent.\n---\n' > "$src/agents/ios-playbook.agent.md"

mkdir -p "$dest/skills/stale"
PLAYBOOK_DEST="$dest" "$ROOT/scripts/sync-playbook.sh" "$src" >/dev/null

[[ "$(cat "$dest/VERSION")" == "9.8.7" ]] || fail "VERSION was not copied"
[[ -f "$dest/agents/ios-playbook.agent.md" ]] || fail "agent was not copied"
[[ -x "$dest/skills/ios-playbook/scripts/run.sh" ]] || fail "scripts lost their execute bit"
[[ ! -e "$dest/skills/stale" ]] || fail "old files were left in playbook/skills"
skill="$dest/skills/ios-playbook/SKILL.md"
grep -q 'the iOS Swift Master skills in this collection' "$skill" || fail "the domain skill note was not rewritten"
! grep -q "Load \`ios-swift-master\`" "$skill" || fail "the old domain skill note is still there"
[[ "$(grep -c '^Source and updates: https://github.com/sahinraj/ios-agent-playbook (MIT)\.$' "$skill")" == 1 ]] || fail "source line missing or repeated"

# Running it again gives the same files.
cp -R "$dest" "$TEST_ROOT/first"
PLAYBOOK_DEST="$dest" "$ROOT/scripts/sync-playbook.sh" "$src" >/dev/null
diff -r "$TEST_ROOT/first" "$dest" >/dev/null || fail "a second sync changed the files"

# A source without the skill is refused.
mkdir -p "$TEST_ROOT/empty"
if PLAYBOOK_DEST="$dest" "$ROOT/scripts/sync-playbook.sh" "$TEST_ROOT/empty" >/dev/null 2>&1; then
  fail "sync accepted a folder with no Playbook"
fi

printf 'All Playbook sync tests passed.\n'
