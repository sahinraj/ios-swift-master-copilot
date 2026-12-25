#!/usr/bin/env bash
# ios-swift-master installer for GitHub Copilot (VS Code, Copilot CLI, Copilot for Xcode)
# Safe to run repeatedly. Run ./install.sh help for usage.

set -euo pipefail

VERSION="2.1.6 (Swift 6.4, iOS 27.1, Xcode 27.3)"
# The single skill that versions before 2.0.0 installed; removed on upgrade if this script put it there.
LEGACY_SKILL="ios-swift-master"
AGENT_FILE="ios-swift-master.agent.md"
BLOCK_START="<!-- ios-swift-master:start -->"
BLOCK_END="<!-- ios-swift-master:end -->"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_SKILLS="$SCRIPT_DIR/skills"
SRC_AGENT="$SCRIPT_DIR/agents/$AGENT_FILE"
SRC_INSTRUCTIONS="$SCRIPT_DIR/instructions/swift.instructions.md"
SRC_BLOCK="$SCRIPT_DIR/instructions/copilot-instructions-block.md"
# The iOS Agent Playbook, copied from sahinraj/ios-agent-playbook by scripts/sync-playbook.sh.
PLAYBOOK_SKILL="ios-playbook"
PLAYBOOK_AGENT_FILE="ios-playbook.agent.md"
SRC_PLAYBOOK_SKILL="$SCRIPT_DIR/playbook/skills/$PLAYBOOK_SKILL"
SRC_PLAYBOOK_AGENT="$SCRIPT_DIR/playbook/agents/$PLAYBOOK_AGENT_FILE"

COPY_MODE=0
ALSO_CLAUDE=0
FORCE=0
PLAYBOOK=1

# Skill folder names, read from skills/ so a new skill needs no change here.
SKILLS=()
for _d in "$SRC_SKILLS"/*/; do
  [[ -f "$_d/SKILL.md" ]] && SKILLS+=("$(basename "$_d")")
done

info()  { printf '  %s\n' "$*"; }
ok()    { printf '  [ok] %s\n' "$*"; }
warn()  { printf '  [warn] %s\n' "$*" >&2; }
fail()  { printf '  [error] %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<EOF
ios-swift-master installer $VERSION

Usage:
  ./install.sh personal [--copy] [--claude] [--force]
      Install for all projects on this Mac.
        Skills -> ~/.copilot/skills/<skill>   (one symlink per skill by default)
        Agent  -> ~/.copilot/agents/$AGENT_FILE
        Playbook -> ~/.copilot/skills/$PLAYBOOK_SKILL and ~/.copilot/agents/$PLAYBOOK_AGENT_FILE
      --copy    copy files instead of symlinking (use if a tool cannot follow symlinks)
      --claude  also link the skills into ~/.claude/skills and the agent into ~/.claude/agents
      --force   replace existing non-managed files (a timestamped backup is kept)
      --no-playbook  leave out the iOS Agent Playbook skill and agent

  ./install.sh project <path-to-repo> [--claude] [--force]
      Install into one repository (required for Copilot for Xcode). Files are copied so they can be committed.
        .github/skills/<skill>/           (one folder per skill)
        .github/agents/$AGENT_FILE
        .github/skills/$PLAYBOOK_SKILL/ and .github/agents/$PLAYBOOK_AGENT_FILE   (unless --no-playbook)
        .github/instructions/swift.instructions.md
        .github/copilot-instructions.md   (managed block appended or updated, your content is kept)
      --claude  also copy the skills into .claude/skills/ for Claude Code
      A Playbook you installed yourself, or with its own installer, is left as it is.

Skills: ${SKILLS[*]}
Also installs the iOS Agent Playbook: the $PLAYBOOK_SKILL skill and $PLAYBOOK_AGENT_FILE (leave out with --no-playbook)

  ./install.sh uninstall-personal
  ./install.sh uninstall-project <path-to-repo>
  ./install.sh verify [<path-to-repo>]
  ./install.sh help
EOF
}

check_sources() {
  [[ "${#SKILLS[@]}" -gt 0 ]] || fail "No skills found in $SRC_SKILLS. Run this script from the unzipped package folder."
  [[ -f "$SRC_AGENT" ]] || fail "Missing $SRC_AGENT"
  [[ -f "$SRC_INSTRUCTIONS" ]] || fail "Missing $SRC_INSTRUCTIONS"
  local skill name
  for skill in "${SKILLS[@]}"; do
    name="$(awk -F': *' '/^name:/{print $2; exit}' "$SRC_SKILLS/$skill/SKILL.md" | tr -d "\"'")"
    [[ "$name" == "$skill" ]] || fail "skills/$skill/SKILL.md name '$name' does not match its folder"
  done
  if [[ "$PLAYBOOK" == 1 ]]; then
    [[ -f "$SRC_PLAYBOOK_SKILL/SKILL.md" ]] || fail "Missing $SRC_PLAYBOOK_SKILL/SKILL.md"
    [[ -f "$SRC_PLAYBOOK_AGENT" ]] || fail "Missing $SRC_PLAYBOOK_AGENT"
  fi
}

# ours <dest> <source>: true when <dest> is absent, or this script put it there.
ours() {
  local dest="$1" src="$2"
  if [[ -L "$dest" ]]; then [[ "$(readlink "$dest")" == "$src" ]]; return; fi
  [[ ! -e "$dest" || -e "$dest/.ios-swift-master-managed" ]]
}

# place_playbook <skills-dir> <agents-dir or ""> <link|copy>: the Playbook skill and agent.
# A copy that this script did not install is kept, unless --force is given.
place_playbook() {
  [[ "$PLAYBOOK" == 1 ]] || return 0
  local sdir="$1" adir="$2" mode="$3"
  local skill="$sdir/$PLAYBOOK_SKILL" agent="$adir/$PLAYBOOK_AGENT_FILE" agent_ours=0
  # A copied agent file is ours when the copied skill next to it is.
  if [[ -n "$adir" ]]; then
    if ours "$agent" "$SRC_PLAYBOOK_AGENT"; then agent_ours=1
    elif [[ -f "$agent" && ! -L "$agent" && -e "$skill/.ios-swift-master-managed" ]]; then agent_ours=1
    fi
  fi
  if [[ "$FORCE" == 1 ]] || ours "$skill" "$SRC_PLAYBOOK_SKILL"; then
    [[ -e "$skill" && ! -L "$skill" && -e "$skill/.ios-swift-master-managed" ]] && rm -rf "$skill"
    place "$SRC_PLAYBOOK_SKILL" "$skill" "$mode"
  else
    info "Kept the iOS Playbook already at $skill (not installed by this script)"
  fi
  [[ -n "$adir" ]] || return 0
  if [[ "$FORCE" == 1 || "$agent_ours" == 1 ]]; then
    [[ -f "$agent" && ! -L "$agent" && "$agent_ours" == 1 ]] && rm -f "$agent"
    place "$SRC_PLAYBOOK_AGENT" "$agent" "$mode"
  else
    info "Kept the iOS Playbook agent already at $agent (not installed by this script)"
  fi
}

# remove_playbook <skills-dir> <agents-dir or "">: removes the Playbook only where this script put it.
remove_playbook() {
  local skill="$1/$PLAYBOOK_SKILL" agent="${2:+$2/$PLAYBOOK_AGENT_FILE}" managed=0
  [[ -e "$skill/.ios-swift-master-managed" ]] && managed=1
  if [[ -L "$skill" && "$(readlink "$skill")" == "$SRC_PLAYBOOK_SKILL" ]] || [[ "$managed" == 1 && ! -L "$skill" ]]; then
    rm -rf "$skill"; ok "Removed $skill"
  fi
  [[ -n "$agent" ]] || return 0
  if [[ -L "$agent" && "$(readlink "$agent")" == "$SRC_PLAYBOOK_AGENT" ]] || [[ "$managed" == 1 && -f "$agent" && ! -L "$agent" ]]; then
    rm -f "$agent"; ok "Removed $agent"
  fi
  return 0
}

# place_skills <skills-dir> <link|copy>: one entry per skill.
place_skills() {
  local dir="$1" mode="$2" skill
  for skill in "${SKILLS[@]}"; do place "$SRC_SKILLS/$skill" "$dir/$skill" "$mode"; done
  remove_legacy "$dir"
}

# remove_legacy <skills-dir>: drops the pre-2.0 single skill, only if this script installed it.
remove_legacy() {
  local p="$1/$LEGACY_SKILL"
  if [[ -L "$p" || -e "$p/.ios-swift-master-managed" ]]; then
    rm -rf "$p"; ok "Removed the old single skill $p (replaced by the skills above)"
  elif [[ -e "$p" ]]; then
    warn "Left $p in place (not managed by this script). Remove it to avoid loading the old skill twice."
  fi
}

# remove_skills <skills-dir>: removes managed skills, including the pre-2.0 one.
remove_skills() {
  local dir="$1" skill p
  for skill in "${SKILLS[@]}" "$LEGACY_SKILL"; do
    p="$dir/$skill"
    if [[ -L "$p" || -e "$p/.ios-swift-master-managed" ]]; then rm -rf "$p"; ok "Removed $p"
    elif [[ -e "$p" ]]; then warn "Skipped $p (not managed by this script)"
    fi
  done
}

backup() {
  local target="$1"
  local stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  mv "$target" "$target.backup-$stamp"
  warn "Existing $target moved to $target.backup-$stamp"
}

# place <source> <destination> <link|copy>
place() {
  local src="$1" dest="$2" mode="$3"
  mkdir -p "$(dirname "$dest")"

  if [[ -L "$dest" ]]; then
    local current
    current="$(readlink "$dest")"
    if [[ "$mode" == "link" && "$current" == "$src" ]]; then
      ok "Already linked: $dest"
      return
    fi
    rm "$dest"
  elif [[ -e "$dest" ]]; then
    if [[ -e "$dest/.ios-swift-master-managed" ]] || { [[ -f "$dest" ]] && grep -qE "ios-swift-master|iOS Swift Master" "$dest"; } || [[ "$FORCE" == 1 ]]; then
      if [[ "$FORCE" == 1 && ! -e "$dest/.ios-swift-master-managed" ]]; then backup "$dest"; else rm -rf "$dest"; fi
    else
      fail "$dest already exists and was not installed by this script. Re-run with --force to back it up and replace it."
    fi
  fi

  if [[ "$mode" == "link" ]]; then
    ln -s "$src" "$dest"
    ok "Linked $dest"
  else
    cp -R "$src" "$dest"
    [[ -d "$dest" ]] && printf '%s\n' "$VERSION" > "$dest/.ios-swift-master-managed"
    ok "Copied $dest"
  fi
}

trim_trailing_blank() {
  awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i = 1; i <= n; i++) print lines[i] }' "$1"
}

merge_block() {
  local file="$1"
  mkdir -p "$(dirname "$file")"
  touch "$file"
  local tmp
  tmp="$(mktemp)"
  awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    $0 == s {skip=1; next}
    $0 == e {skip=0; next}
    !skip {print}
  ' "$file" > "$tmp"
  trim_trailing_blank "$tmp" > "$tmp.trim"
  if [[ -s "$tmp.trim" ]]; then
    { cat "$tmp.trim"; printf '\n'; cat "$SRC_BLOCK"; } > "$file"
  else
    cat "$SRC_BLOCK" > "$file"
  fi
  rm -f "$tmp" "$tmp.trim"
  ok "Updated managed block in $file"
}

remove_block() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp)"
  awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    $0 == s {skip=1; next}
    $0 == e {skip=0; next}
    !skip {print}
  ' "$file" > "$tmp"
  if [[ -z "$(tr -d '[:space:]' < "$tmp")" ]]; then
    rm -f "$file"
    ok "Removed $file (it only contained the managed block)"
  else
    trim_trailing_blank "$tmp" > "$file"
    ok "Removed managed block from $file"
  fi
  rm -f "$tmp"
}

install_personal() {
  check_sources
  local mode="link"
  [[ "$COPY_MODE" == 1 ]] && mode="copy"
  echo "Installing personal skills and agent ($mode mode)"
  place_skills "$HOME/.copilot/skills" "$mode"
  place "$SRC_AGENT" "$HOME/.copilot/agents/$AGENT_FILE" "$mode"
  place_playbook "$HOME/.copilot/skills" "$HOME/.copilot/agents" "$mode"
  if [[ "$ALSO_CLAUDE" == 1 ]]; then
    place_skills "$HOME/.claude/skills" "$mode"
    place "$SRC_AGENT" "$HOME/.claude/agents/$AGENT_FILE" "$mode"
    place_playbook "$HOME/.claude/skills" "$HOME/.claude/agents" "$mode"
  fi
  echo
  info "Next: restart VS Code (or run /skills reload in Copilot CLI)."
  if [[ -n "${IOS_SWIFT_MASTER_BOOTSTRAP:-}" ]]; then
    info "Copilot for Xcode needs a project install:"
    info "  curl -fsSL $IOS_SWIFT_MASTER_BOOTSTRAP | bash -s -- project /path/to/repo"
  else
    info "Copilot for Xcode needs a project install: ./install.sh project /path/to/repo"
  fi
}

install_project() {
  local repo="${1:-}"
  [[ -n "$repo" ]] || fail "Provide a repository path: ./install.sh project /path/to/repo"
  [[ -d "$repo" ]] || fail "Not a directory: $repo"
  check_sources
  repo="$(cd "$repo" && pwd)"
  echo "Installing into $repo/.github"
  place_skills "$repo/.github/skills" copy
  place "$SRC_AGENT" "$repo/.github/agents/$AGENT_FILE" copy
  place_playbook "$repo/.github/skills" "$repo/.github/agents" copy
  place "$SRC_INSTRUCTIONS" "$repo/.github/instructions/swift.instructions.md" copy
  merge_block "$repo/.github/copilot-instructions.md"
  if [[ "$ALSO_CLAUDE" == 1 ]]; then
    place_skills "$repo/.claude/skills" copy
    place_playbook "$repo/.claude/skills" "" copy
  fi
  echo
  if [[ "$ALSO_CLAUDE" == 1 ]]; then
    info "Next: commit .github/ and .claude/ so teammates, Copilot cloud agent and Claude Code get it."
  else
    info "Next: commit .github/ so teammates and Copilot cloud agent get it."
  fi
  info "In Xcode: reopen the project in Copilot for Xcode and pick 'iOS Swift Master' in the agent menu."
}

uninstall_personal() {
  echo "Removing personal install"
  remove_skills "$HOME/.copilot/skills"
  remove_skills "$HOME/.claude/skills"
  remove_playbook "$HOME/.copilot/skills" "$HOME/.copilot/agents"
  remove_playbook "$HOME/.claude/skills" "$HOME/.claude/agents"
  for p in "$HOME/.copilot/agents/$AGENT_FILE" "$HOME/.claude/agents/$AGENT_FILE"; do
    if [[ -L "$p" || -e "$p/.ios-swift-master-managed" ]]; then rm -rf "$p"; ok "Removed $p"
    elif [[ -f "$p" ]] && grep -q "iOS Swift Master" "$p"; then rm -f "$p"; ok "Removed $p"
    elif [[ -e "$p" ]]; then warn "Skipped $p (not managed by this script)"
    fi
  done
}

uninstall_project() {
  local repo="${1:-}"
  [[ -d "$repo" ]] || fail "Provide a repository path: ./install.sh uninstall-project /path/to/repo"
  repo="$(cd "$repo" && pwd)"
  echo "Removing project install from $repo/.github"
  remove_playbook "$repo/.github/skills" "$repo/.github/agents"
  remove_playbook "$repo/.claude/skills" ""
  local skill
  for skill in "${SKILLS[@]}" "$LEGACY_SKILL"; do
    [[ -e "$repo/.github/skills/$skill/.ios-swift-master-managed" ]] && { rm -rf "$repo/.github/skills/$skill"; ok "Removed $repo/.github/skills/$skill"; }
    [[ -e "$repo/.claude/skills/$skill/.ios-swift-master-managed" ]] && { rm -rf "$repo/.claude/skills/$skill"; ok "Removed $repo/.claude/skills/$skill"; }
  done
  local agent="$repo/.github/agents/$AGENT_FILE"
  [[ -f "$agent" ]] && grep -q "iOS Swift Master" "$agent" && { rm -f "$agent"; ok "Removed $agent"; }
  local instr="$repo/.github/instructions/swift.instructions.md"
  [[ -f "$instr" ]] && grep -qE "ios-swift-master|iOS Swift Master" "$instr" && { rm -f "$instr"; ok "Removed $instr"; }
  remove_block "$repo/.github/copilot-instructions.md"
}

verify() {
  local repo="${1:-}"
  echo "ios-swift-master $VERSION"
  check_sources && ok "Package is valid (names match folders, all files present)"
  local refs skill p
  refs="$(find "$SRC_SKILLS" -path '*/references/*.md' | wc -l | tr -d ' ')"
  ok "${#SKILLS[@]} skills, $refs reference files"
  [[ -f "$SCRIPT_DIR/playbook/VERSION" ]] && ok "iOS Agent Playbook $(cat "$SCRIPT_DIR/playbook/VERSION")"
  # report <skills-dir>: one line per skill, plus a warning for a leftover pre-2.0 skill.
  report() {
    for skill in "${SKILLS[@]}"; do
      p="$1/$skill/SKILL.md"
      [[ -e "$p" ]] && ok "Found $p" || info "Not installed: $p"
    done
    [[ -e "$1/$PLAYBOOK_SKILL/SKILL.md" ]] && ok "Found $1/$PLAYBOOK_SKILL/SKILL.md" || info "Not installed: $1/$PLAYBOOK_SKILL/SKILL.md"
    [[ -e "$1/$LEGACY_SKILL" ]] && warn "Old single skill still present: $1/$LEGACY_SKILL (run the install again, or remove it)"
    return 0
  }
  report "$HOME/.copilot/skills"
  report "$HOME/.claude/skills"
  for p in "$HOME/.copilot/agents/$AGENT_FILE" "$HOME/.claude/agents/$AGENT_FILE" \
           "$HOME/.copilot/agents/$PLAYBOOK_AGENT_FILE" "$HOME/.claude/agents/$PLAYBOOK_AGENT_FILE"; do
    [[ -e "$p" ]] && ok "Found $p" || info "Not installed: $p"
  done
  if [[ -n "$repo" ]]; then
    report "$repo/.github/skills"
    for p in "$repo/.github/agents/$AGENT_FILE" "$repo/.github/agents/$PLAYBOOK_AGENT_FILE" \
             "$repo/.github/instructions/swift.instructions.md" "$repo/.github/copilot-instructions.md"; do
      [[ -e "$p" ]] && ok "Found $p" || info "Not installed: $p"
    done
    [[ -d "$repo/.claude/skills" ]] && report "$repo/.claude/skills"
  fi
  return 0
}

cmd="${1:-help}"
shift || true
ARGS=()
for arg in "$@"; do
  case "$arg" in
    --copy) COPY_MODE=1 ;;
    --claude) ALSO_CLAUDE=1 ;;
    --force) FORCE=1 ;;
    --no-playbook) PLAYBOOK=0 ;;
    *) ARGS+=("$arg") ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

case "$cmd" in
  personal) install_personal ;;
  project) install_project "${1:-}" ;;
  uninstall-personal) uninstall_personal ;;
  uninstall-project) uninstall_project "${1:-}" ;;
  verify) verify "${1:-}" ;;
  help|-h|--help) usage ;;
  *) usage; exit 1 ;;
esac
