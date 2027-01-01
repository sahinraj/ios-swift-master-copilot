#!/usr/bin/env bash
# The installer must not lose anything the user made or edited. Each case runs on its own in a new
# home folder and a new project (with spaces in their names), and every case runs even if one fails.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

cases=0
failed=0

die() { printf '    %s\n' "$*" >&2; exit 1; }

# check <name> <function>: runs one case in a subshell with HOME, P (a project), PG (its .github),
# CS (~/.copilot/skills), CA (~/.copilot/agents), OUT (the last run's output) and MINE (a folder of
# the user's own, outside both).
check() {
  local name="$1" fn="$2"
  cases=$((cases + 1))
  if (
    HOME="$TEST_ROOT/case $cases/home"; export HOME
    P="$TEST_ROOT/case $cases/my project"; PG="$P/.github"
    CS="$HOME/.copilot/skills"; CA="$HOME/.copilot/agents"
    OUT="$TEST_ROOT/case $cases/out"; MINE="$TEST_ROOT/case $cases/mine"
    mkdir -p "$HOME" "$P" "$MINE"
    printf 'my words\n' > "$MINE/SKILL.md"
    "$fn"
  ); then
    printf '  [ok] %s\n' "$name"
  else
    printf '  [FAIL] %s\n' "$name"
    failed=$((failed + 1))
  fi
}

# works <args>..., refuses <args>...: runs install.sh and expects that exit status.
works() { "${PACKAGE:-$ROOT}/install.sh" "$@" >"$OUT" 2>&1 || { cat "$OUT" >&2; die "install.sh $* failed"; }; }
refuses() { ! "${PACKAGE:-$ROOT}/install.sh" "$@" >"$OUT" 2>&1 || die "install.sh $* should have stopped"; }

says() { grep -qF -- "$1" "$OUT" || { cat "$OUT" >&2; die "the output does not say: $1"; }; }
quiet_about() { ! grep -qF -- "$1" "$OUT" || { cat "$OUT" >&2; die "the output should not say: $1"; }; }
has() { grep -qxF -- "$2" "$1" 2>/dev/null || die "$1 lost the line: $2"; }
there() { [[ -e "$1" || -L "$1" ]] || die "missing: $1"; }
gone() { [[ ! -e "$1" && ! -L "$1" ]] || die "still there: $1"; }
links_to() { [[ -L "$1" && "$(readlink "$1")" == "$2" ]] || die "$1 no longer links to $2"; }
same() { cmp -s "$1" "$2" || die "$1 differs from $2"; }
# snapshot <folder>: every path in it with its checksum or link target, to compare before and after.
snapshot() {
  (cd "$1" && find . | LC_ALL=C sort | while IFS= read -r f; do
    if [[ -L "$f" ]]; then printf '%s -> %s\n' "$f" "$(readlink "$f")"
    elif [[ -f "$f" ]]; then printf '%s %s\n' "$f" "$(cksum < "$f")"
    else printf '%s\n' "$f"
    fi
  done)
}
unchanged() { [[ "$(snapshot "$1")" == "$2" ]] || die "$1 changed"; }
# backups <path>: how many backups of it there are.
backups() { local n=0 f; for f in "$1".backup-*; do [[ ! -e "$f" && ! -L "$f" ]] || n=$((n + 1)); done; printf '%s\n' "$n"; }

# --- Your own symlinks

personal_symlinks() {
  mkdir -p "$CS" "$CA"
  ln -s "$MINE" "$CS/swiftui"
  ln -s "$MINE/SKILL.md" "$CA/ios-swift-master.agent.md"
  local before; before="$(snapshot "$HOME")"
  refuses personal
  says "$CS/swiftui (a symlink to $MINE)"
  says "$CA/ios-swift-master.agent.md"
  unchanged "$HOME" "$before"
}
check "personal: your own symlinks stop the install, and nothing is changed" personal_symlinks

personal_symlinks_force() {
  mkdir -p "$CS"
  ln -s "$MINE" "$CS/swiftui"
  works personal --force
  links_to "$CS/swiftui" "$ROOT/skills/swiftui"
  [[ "$(backups "$CS/swiftui")" == 1 ]] || die "no backup of the symlink"
  links_to "$(echo "$CS"/swiftui.backup-*)" "$MINE"
  has "$MINE/SKILL.md" "my words"
}
check "personal --force: a symlink of yours is backed up" personal_symlinks_force

uninstall_symlinks() {
  mkdir -p "$CS" "$CA" "$MINE/managed"
  printf '2.1.9\n' > "$MINE/managed/.ios-swift-master-managed"
  ln -s "$MINE" "$CS/swiftui"
  ln -s "$MINE" "$CS/ios-swift-master"
  ln -s "$MINE/managed" "$CS/testing"
  ln -s "$MINE/SKILL.md" "$CA/ios-swift-master.agent.md"
  works uninstall-personal
  links_to "$CS/swiftui" "$MINE"
  links_to "$CS/ios-swift-master" "$MINE"
  links_to "$CS/testing" "$MINE/managed"
  links_to "$CA/ios-swift-master.agent.md" "$MINE/SKILL.md"
  there "$MINE/managed/.ios-swift-master-managed"
  says "Skipped $CS/swiftui"
}
check "uninstall-personal: your own symlinks stay" uninstall_symlinks

legacy_symlink() {
  mkdir -p "$CS"
  ln -s "$MINE" "$CS/ios-swift-master"
  works personal
  links_to "$CS/ios-swift-master" "$MINE"
  says "Left $CS/ios-swift-master"
}
check "personal: your own symlink with the old skill's name stays" legacy_symlink

project_symlink() {
  mkdir -p "$PG/skills"
  ln -s "$MINE" "$PG/skills/swiftui"
  refuses project "$P"
  links_to "$PG/skills/swiftui" "$MINE"
}
check "project: your own symlink stops the install" project_symlink

# --- Links to this package that moved

moved_clone() {
  local old="$TEST_ROOT/case $cases/ios-swift-master-old"
  mkdir -p "$old"
  cp -R "$ROOT/install.sh" "$ROOT/skills" "$ROOT/agents" "$ROOT/instructions" "$ROOT/playbook" "$ROOT/scripts" "$old/"
  PACKAGE="$old" works personal --no-playbook
  works personal --no-playbook                       # switched to another copy that is still there
  links_to "$CS/swiftui" "$ROOT/skills/swiftui"
  links_to "$CA/ios-swift-master.agent.md" "$ROOT/agents/ios-swift-master.agent.md"
  PACKAGE="$old" works personal --no-playbook
  rm -rf "$old"
  works personal --no-playbook                       # the old copy was deleted
  links_to "$CS/swiftui" "$ROOT/skills/swiftui"
  [[ "$(backups "$CS/swiftui")" == 0 ]] || die "made a needless backup"
}
check "personal: links to another copy of this package are updated" moved_clone

# --- Your own files that mention this package

own_instructions() {
  mkdir -p "$PG/instructions" "$PG/agents"
  printf 'Our rules, next to iOS Swift Master.\n' > "$PG/instructions/swift.instructions.md"
  local before; before="$(snapshot "$P")"
  refuses project "$P"
  says "$PG/instructions/swift.instructions.md already exists"
  unchanged "$P" "$before"
  works uninstall-project "$P"
  has "$PG/instructions/swift.instructions.md" "Our rules, next to iOS Swift Master."
  works project "$P" --force
  same "$PG/instructions/swift.instructions.md" "$ROOT/instructions/swift.instructions.md"
  has "$(echo "$PG"/instructions/swift.instructions.md.backup-*)" "Our rules, next to iOS Swift Master."
}
check "project: your own swift.instructions.md that mentions this package is kept" own_instructions

own_agent() {
  mkdir -p "$PG/agents" "$CA"
  printf 'My agent, based on iOS Swift Master.\n' | tee "$PG/agents/ios-swift-master.agent.md" > "$CA/ios-swift-master.agent.md"
  refuses project "$P"
  refuses personal
  works uninstall-project "$P"
  works uninstall-personal
  has "$PG/agents/ios-swift-master.agent.md" "My agent, based on iOS Swift Master."
  has "$CA/ios-swift-master.agent.md" "My agent, based on iOS Swift Master."
}
check "your own agent file that mentions this package is kept" own_agent

edited_agent() {
  works project "$P"
  printf 'my edit\n' >> "$PG/agents/ios-swift-master.agent.md"
  printf 'my edit\n' >> "$PG/instructions/swift.instructions.md"
  refuses project "$P"
  has "$PG/agents/ios-swift-master.agent.md" "my edit"
  works uninstall-project "$P"
  has "$PG/agents/ios-swift-master.agent.md" "my edit"
  has "$PG/instructions/swift.instructions.md" "my edit"
  says "Skipped $PG/agents/ios-swift-master.agent.md"
}
check "an installed agent or instructions file you edited is kept" edited_agent

# --- Files in an installed skill folder

added_file() {
  works project "$P" --claude
  printf 'my notes\n' > "$PG/skills/swiftui/references/our-notes.md"
  printf 'my notes\n' > "$P/.claude/skills/swiftui/our notes.md"
  works project "$P" --claude
  has "$PG/skills/swiftui/references/our-notes.md" "my notes"
  has "$P/.claude/skills/swiftui/our notes.md" "my notes"
  says "Kept your file $PG/skills/swiftui/references/our-notes.md"
  works project "$P" --claude --force
  has "$PG/skills/swiftui/references/our-notes.md" "my notes"
  works uninstall-project "$P"
  has "$PG/skills/swiftui/references/our-notes.md" "my notes"
  has "$P/.claude/skills/swiftui/our notes.md" "my notes"
  gone "$PG/skills/swiftui/SKILL.md"
  gone "$PG/skills/swiftui/.ios-swift-master-managed"
  gone "$PG/skills/swiftdata"
}
check "a file you added to an installed skill folder stays" added_file

edited_skill() {
  works project "$P"
  printf 'my edit\n' >> "$PG/skills/swiftui/SKILL.md"
  local before; before="$(snapshot "$P")"
  refuses project "$P"
  says "$PG/skills/swiftui/SKILL.md already exists"
  unchanged "$P" "$before"
  works project "$P" --force
  same "$PG/skills/swiftui/SKILL.md" "$ROOT/skills/swiftui/SKILL.md"
  has "$(echo "$PG"/skills/swiftui/SKILL.md.backup-*)" "my edit"
  printf 'my second edit\n' >> "$PG/skills/swiftui/SKILL.md"
  works uninstall-project "$P"
  has "$PG/skills/swiftui/SKILL.md" "my second edit"
}
check "an installed skill you edited is kept, or backed up with --force" edited_skill

copy_to_link() {
  works personal --copy
  printf 'my notes\n' > "$CS/swiftui/our-notes.md"
  refuses personal
  has "$CS/swiftui/our-notes.md" "my notes"
  works personal --force
  links_to "$CS/swiftui" "$ROOT/skills/swiftui"
  has "$(echo "$CS"/swiftui.backup-*/our-notes.md)" "my notes"
  links_to "$CS/swiftdata" "$ROOT/skills/swiftdata"
  [[ "$(backups "$CS/swiftdata")" == 0 ]] || die "backed up an unedited copy"
}
check "going from --copy to links keeps a file you added" copy_to_link

package_folder() {
  local clone="$TEST_ROOT/case $cases/clone"
  mkdir -p "$clone" "$HOME/.copilot"
  cp -R "$ROOT/install.sh" "$ROOT/skills" "$ROOT/agents" "$ROOT/instructions" "$ROOT/playbook" "$ROOT/scripts" "$clone/"
  ln -s "$clone/skills" "$CS"
  local before; before="$(snapshot "$clone/skills/swiftui")"
  PACKAGE="$clone" works personal --force --no-playbook
  unchanged "$clone/skills/swiftui" "$before"
  PACKAGE="$clone" works uninstall-personal
  unchanged "$clone/skills/swiftui" "$before"
}
check "a skills folder that links to the package itself is left alone" package_folder

# --- Backups

same_second() {
  local bin="$TEST_ROOT/case $cases/bin"
  mkdir -p "$bin" "$CS/swiftui" "$CA"
  printf '#!/bin/sh\necho 20270101-000000\n' > "$bin/date"
  chmod +x "$bin/date"
  PATH="$bin:$PATH"
  printf 'first\n' | tee "$CS/swiftui/mine.md" > "$CA/ios-swift-master.agent.md"
  works personal --force
  rm "$CS/swiftui" "$CA/ios-swift-master.agent.md"
  mkdir "$CS/swiftui"
  printf 'second\n' | tee "$CS/swiftui/mine.md" > "$CA/ios-swift-master.agent.md"
  works personal --force
  has "$CS/swiftui.backup-20270101-000000/mine.md" "first"
  has "$CS/swiftui.backup-20270101-000000-2/mine.md" "second"
  has "$CA/ios-swift-master.agent.md.backup-20270101-000000" "first"
  has "$CA/ios-swift-master.agent.md.backup-20270101-000000-2" "second"
}
check "--force twice in the same second keeps both backups" same_second

# --- The Playbook

own_playbook_agent() {
  mkdir -p "$PG/agents" "$CA"
  printf 'my agent\n' | tee "$PG/agents/ios-playbook.agent.md" > "$CA/ios-playbook.agent.md"
  works project "$P"
  works project "$P"
  has "$PG/agents/ios-playbook.agent.md" "my agent"
  works uninstall-project "$P"
  has "$PG/agents/ios-playbook.agent.md" "my agent"
  gone "$PG/skills/ios-playbook"
  works personal --copy
  works personal --copy
  has "$CA/ios-playbook.agent.md" "my agent"
  works uninstall-personal
  has "$CA/ios-playbook.agent.md" "my agent"
  gone "$CS/ios-playbook"
}
check "your own Playbook agent survives two installs and an uninstall" own_playbook_agent

our_playbook_agent() {
  works project "$P"
  works project "$P"
  same "$PG/agents/ios-playbook.agent.md" "$ROOT/playbook/agents/ios-playbook.agent.md"
  works uninstall-project "$P"
  gone "$PG/agents/ios-playbook.agent.md"
  gone "$PG/skills/ios-playbook"
  works personal --copy
  works personal --copy
  works uninstall-personal
  gone "$CA/ios-playbook.agent.md"
  gone "$CS/ios-playbook"
}
check "the Playbook this script installed is updated and removed" our_playbook_agent

edited_playbook() {
  works project "$P"
  printf 'my edit\n' >> "$PG/agents/ios-playbook.agent.md"
  printf 'my edit\n' >> "$PG/skills/ios-playbook/SKILL.md"
  works project "$P"
  has "$PG/agents/ios-playbook.agent.md" "my edit"
  has "$PG/skills/ios-playbook/SKILL.md" "my edit"
  says "Kept the iOS Playbook already at $PG/skills/ios-playbook"
  works uninstall-project "$P"
  has "$PG/agents/ios-playbook.agent.md" "my edit"
  has "$PG/skills/ios-playbook/SKILL.md" "my edit"
}
check "a Playbook you edited is kept" edited_playbook

# --- The managed block in .github/copilot-instructions.md

START='<!-- ios-swift-master:start -->'
END='<!-- ios-swift-master:end -->'

no_end_marker() {
  mkdir -p "$PG"
  printf '# Ours\n%s\nold block\n# More of ours\n' "$START" > "$PG/copilot-instructions.md"
  local before; before="$(snapshot "$P")"
  refuses project "$P"
  says "a start marker on line 2 with no end marker"
  unchanged "$P" "$before"
  refuses project "$P" --force
  unchanged "$P" "$before"
  refuses uninstall-project "$P"
  unchanged "$P" "$before"
  works verify "$P"
  says "a start marker on line 2 with no end marker"
}
check "a block with no end marker stops install and uninstall" no_end_marker

other_marker_mistakes() {
  mkdir -p "$PG"
  printf '%s\n# Ours\n' "$END" > "$PG/copilot-instructions.md"
  refuses project "$P"
  says "an end marker on line 1 with no start marker"
  printf '%s\nblock\n# Ours\n%s\nblock\n%s\n' "$START" "$START" "$END" > "$PG/copilot-instructions.md"
  refuses project "$P"
  says "a second start marker on line 4"
  has "$PG/copilot-instructions.md" "# Ours"
}
check "other unpaired block markers stop the install" other_marker_mistakes

crlf_block() {
  works project "$P"
  printf '# Ours\n\n%s\n\n# After\n' "$(cat "$PG/copilot-instructions.md")" | awk '{ printf "%s\r\n", $0 }' > "$PG/crlf"
  mv "$PG/crlf" "$PG/copilot-instructions.md"
  works project "$P"
  quiet_about "Saved a copy"
  [[ "$(grep -c "$START" "$PG/copilot-instructions.md")" == 1 ]] || die "the block is there twice"
  works uninstall-project "$P"
  ! grep -q "$START" "$PG/copilot-instructions.md" || die "the block is still there"
  grep -q '# Ours' "$PG/copilot-instructions.md" && grep -q '# After' "$PG/copilot-instructions.md" || die "text around the block was lost"
}
check "a block with Windows line endings is updated once and removed" crlf_block

mentioned_marker() {
  mkdir -p "$PG"
  printf 'Do not touch the `%s` line.\n' "$START" > "$PG/copilot-instructions.md"
  works project "$P"
  works uninstall-project "$P"
  has "$PG/copilot-instructions.md" "Do not touch the \`$START\` line."
}
check "a marker named in a sentence is only text" mentioned_marker

no_block() {
  mkdir -p "$PG"
  printf '# Ours\n\n\n' > "$PG/copilot-instructions.md"
  local before; before="$(snapshot "$P")"
  works uninstall-project "$P"
  unchanged "$P" "$before"
  : > "$PG/copilot-instructions.md"
  works uninstall-project "$P"
  there "$PG/copilot-instructions.md"
}
check "uninstall leaves an instructions file with no block as it is" no_block

edited_block() {
  works project "$P"
  awk -v s="$START" '{ print } $0 == s { print "my line in the block" }' "$PG/copilot-instructions.md" > "$PG/new"
  mv "$PG/new" "$PG/copilot-instructions.md"
  works project "$P"
  has "$(echo "$PG"/copilot-instructions.md.backup-*)" "my line in the block"
  awk -v s="$START" '{ print } $0 == s { print "my second line" }' "$PG/copilot-instructions.md" > "$PG/new"
  mv "$PG/new" "$PG/copilot-instructions.md"
  works uninstall-project "$P"
  has "$PG/copilot-instructions.md" "my second line"
  says "Left the managed block"
}
check "text you added inside the block is saved" edited_block

linked_instructions() {
  mkdir -p "$PG"
  printf '# Shared\n' > "$MINE/shared.md"
  ln -s "$MINE/shared.md" "$PG/copilot-instructions.md"
  works project "$P"
  links_to "$PG/copilot-instructions.md" "$MINE/shared.md"
  has "$MINE/shared.md" "# Shared"
  works uninstall-project "$P"
  links_to "$PG/copilot-instructions.md" "$MINE/shared.md"
  has "$MINE/shared.md" "# Shared"
  : > "$MINE/shared.md"
  works project "$P"
  works uninstall-project "$P"
  links_to "$PG/copilot-instructions.md" "$MINE/shared.md"
}
check "a symlinked instructions file stays a symlink" linked_instructions

# --- Installs and uninstalls that should stay quiet

clean_round_trip() {
  works project "$P" --claude
  works project "$P" --claude
  quiet_about "[warn]"
  works uninstall-project "$P"
  quiet_about "[warn]"
  [[ -z "$(find "$P" -type f)" ]] || die "left behind: $(find "$P" -type f)"
  works project "$P"
  rm "$PG/agents/ios-swift-master.agent.md" "$PG/copilot-instructions.md"   # removed by hand first
  works uninstall-project "$P"
  [[ -z "$(find "$P" -type f)" ]] || die "left behind: $(find "$P" -type f)"
  works personal --claude
  works personal --copy --claude
  works personal --claude
  quiet_about "[warn]"
  works personal --copy --claude
  works uninstall-personal
  quiet_about "[warn]"
  [[ -z "$(find "$HOME" -type f -o -type l)" ]] || die "left behind: $(find "$HOME" -type f -o -type l)"
}
check "an untouched install updates and uninstalls with nothing left behind" clean_round_trip

old_install() {
  # What 2.1.9 and earlier left: a marker with only a version, and nothing next to single files.
  works project "$P" --claude
  find "$P" -name .ios-swift-master-managed | while IFS= read -r f; do printf '2.1.9\n' > "$f"; done
  rm "$PG/.ios-swift-master-managed"
  works project "$P" --claude
  quiet_about "[warn]"
  works uninstall-project "$P"
  [[ -z "$(find "$P" -type f)" ]] || die "left behind: $(find "$P" -type f)"
}
check "an install by an older version updates and uninstalls cleanly" old_install

windows_checkout() {
  works project "$P"
  find "$P" -type f | while IFS= read -r f; do
    awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$f" > "$f.crlf"; cat "$f.crlf" > "$f"; rm "$f.crlf"
  done
  works project "$P"
  quiet_about "[warn]"
}
check "a project checked out with Windows line endings updates cleanly" windows_checkout

if [[ "$failed" -gt 0 ]]; then
  printf 'FAIL: %s of %s cases\n' "$failed" "$cases" >&2
  exit 1
fi
printf 'All %s cases passed.\n' "$cases"
