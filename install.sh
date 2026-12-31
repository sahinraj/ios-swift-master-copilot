#!/usr/bin/env bash
# ios-swift-master installer for GitHub Copilot (VS Code, Copilot CLI, Copilot for Xcode)
# Safe to run repeatedly. Run ./install.sh help for usage.

set -euo pipefail

VERSION="2.1.9 (Swift 6.4, iOS 27.1, Xcode 27.3)"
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
# What this script installed is recorded in a file of this name, in each copied skill folder and in
# the folder above agents/ and instructions/. Line 1 is the version; each line after it is
# "<cksum> <bytes> <name>" for one file. Versions up to 2.1.9 wrote line 1 only, and only in skill
# folders, so their files are recognized by the checksums in LEGACY_LIST instead.
MARKER=".ios-swift-master-managed"
LEGACY_LIST="$SCRIPT_DIR/scripts/legacy-files.txt"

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
      --force   replace files, folders and symlinks that you made or edited (a timestamped backup is kept)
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

  Without --force, an install stops before changing anything if something you made or edited is in
  the way. Files you added to an installed skill folder are always kept.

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
  [[ -f "$SRC_BLOCK" ]] || fail "Missing $SRC_BLOCK"
  [[ -f "$LEGACY_LIST" ]] || fail "Missing $LEGACY_LIST"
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

# --- Telling this script's files from yours

# sum_of <file>: "<cksum> <bytes>", ignoring carriage returns so a Windows checkout matches.
sum_of() { LC_ALL=C tr -d '\r' < "$1" | cksum; }

# recorded <marker file> <sum> <name>: true if an install wrote exactly this file.
recorded() {
  [[ -f "$1" ]] && grep -qxF -- "$2 $3" <<<"$(LC_ALL=C tr -d '\r' < "$1")"
}

# shipped_before <sum> <package path>: true if a version up to 2.1.9 shipped exactly this file.
shipped_before() { grep -qxF -- "$1 $2" "$LEGACY_LIST"; }

# is_our_text <file> <package file> <marker file> <name in marker>: true if it is an unedited copy.
is_our_text() {
  local file="$1" src="$2" sum
  [[ -f "$file" && ! -L "$file" ]] || return 1
  [[ -f "$src" ]] && cmp -s "$file" "$src" && return 0
  sum="$(sum_of "$file")"
  recorded "$3" "$sum" "$4" || shipped_before "$sum" "${src#"$SCRIPT_DIR"/}"
}

# Single files are recorded one folder up: agents/x.agent.md in <root>/.ios-swift-master-managed.
record_file() { printf '%s/%s\n' "$(dirname "$(dirname "$1")")" "$MARKER"; }
record_name() { printf '%s/%s\n' "$(basename "$(dirname "$1")")" "$(basename "$1")"; }

# set_record <marker file> <name> [<sum>]: replaces the line for <name>, or drops it without <sum>.
set_record() {
  local file="$1" name="$2" sum="${3:-}" lines="" nl=$'\n'
  if [[ -f "$file" ]]; then
    lines="$(NAME="$name" awk '
      { sub(/\r$/, ""); n = $0; sub(/^[0-9]+ [0-9]+ /, "", n) }
      NR > 1 && n != ENVIRON["NAME"] { print }
    ' "$file")"
  elif [[ -z "$sum" ]]; then
    return 0
  fi
  if [[ -n "$sum" ]]; then
    [[ -z "$lines" ]] || lines="$lines$nl"
    lines="$lines$sum $name"
  fi
  if [[ -n "$lines" ]]; then printf '%s\n%s\n' "$VERSION" "$lines" > "$file"; else rm -f "${file:?}"; fi
}

is_our_file() { is_our_text "$1" "$2" "$(record_file "$1")" "$(record_name "$1")"; }

# is_our_link <symlink> <package path>: true if it points at this package, or at another copy of it
# (you moved the clone, or switched between a clone and the one-line install).
is_our_link() {
  local link="$1" src="$2" target root rel
  rel="${src#"$SCRIPT_DIR"/}"
  target="$(readlink "$link")"
  [[ "$target" == "$src" ]] && return 0
  [[ "$target" == /* ]] || target="$(dirname "$link")/$target"
  target="${target%/}"
  [[ -e "$src" && "$target" -ef "$src" ]] && return 0
  case "$target" in
    */"$rel") root="${target%/"$rel"}" ;;
    *) return 1 ;;
  esac
  if [[ -e "$root" ]]; then
    [[ -f "$root/install.sh" ]] && grep -qxF "BLOCK_START=\"$BLOCK_START\"" "$root/install.sh"
  else
    [[ "$(basename "$root")" == *ios-swift-master* ]]
  fi
}

# folder_files <folder>: every file and symlink in it, as relative paths, without the marker.
folder_files() {
  (cd "$1" && find . \( -type f -o -type l \) ! -path "./$MARKER" ! -name .DS_Store | sed 's#^\./##' | LC_ALL=C sort)
}

is_managed_folder() { [[ -d "$1" && ! -L "$1" && -f "$1/$MARKER" ]]; }

# in_the_way <package path> <destination> <link|copy>: prints whatever of yours an install would
# have to replace, one path to a line. Nothing means it is safe to go ahead.
in_the_way() {
  local src="$1" dest="$2" mode="$3" rel
  [[ -e "$dest" || -L "$dest" ]] || return 0
  if [[ -L "$dest" ]]; then
    is_our_link "$dest" "$src" || printf '%s\n' "$dest"
  elif [[ "$dest" -ef "$src" ]]; then
    return 0
  elif [[ -d "$src" ]] && is_managed_folder "$dest"; then
    # A copy only needs its own names free. A link needs the whole folder gone.
    folder_files "$dest" | while IFS= read -r rel; do
      [[ "$mode" == "link" || -e "$src/$rel" ]] || continue
      is_our_text "$dest/$rel" "$src/$rel" "$dest/$MARKER" "$rel" || printf '%s\n' "$dest/$rel"
    done
  else
    is_our_file "$dest" "$src" || printf '%s\n' "$dest"
  fi
}

# describe <path>: the path, and where it points if it is a symlink.
describe() {
  if [[ -L "$1" ]]; then printf '%s (a symlink to %s)\n' "$1" "$(readlink "$1")"; else printf '%s\n' "$1"; fi
}

# preflight <link|copy> (<package path> <destination>)...: stops before anything is changed if
# something of yours is in the way.
preflight() {
  local mode="$1" path found=0
  shift
  [[ "$FORCE" == 1 ]] && return 0
  while [[ $# -gt 0 ]]; do
    while IFS= read -r path; do
      [[ -n "$path" ]] || continue
      warn "$(describe "$path") already exists and was not installed by this script, or was edited since."
      found=1
    done <<<"$(in_the_way "$1" "$2" "$mode")"
    shift 2
  done
  [[ "$found" == 1 ]] || return 0
  if [[ -n "${IOS_SWIFT_MASTER_BOOTSTRAP:-}" ]]; then
    warn "With the one-line install, add --force to the end: curl -fsSL $IOS_SWIFT_MASTER_BOOTSTRAP | bash -s -- personal --force"
  fi
  fail "Nothing was changed. Re-run with --force to back up what is listed above and replace it."
}

# --- Installing and removing

# backup <path> [copy]: moves it aside, or copies it, under a name nothing else has.
backup() {
  local target="$1" how="${2:-move}" base to n=2
  base="$target.backup-$(date +%Y%m%d-%H%M%S)"
  to="$base"
  while [[ -e "$to" || -L "$to" ]]; do to="$base-$n"; n=$((n + 1)); done
  if [[ "$how" == "copy" ]]; then
    cp "$target" "$to"
    warn "Saved a copy of $target as $to"
  else
    mv "$target" "$to"
    warn "Existing $target moved to $to"
  fi
}

# remove_our_files <folder> <package folder>: removes what this script put there and nothing else.
remove_our_files() {
  local dir="$1" src="$2" rel parent
  find "$dir" -type f -name .DS_Store -exec rm -f {} +
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    is_our_text "$dir/$rel" "$src/$rel" "$dir/$MARKER" "$rel" || continue
    rm -f "${dir:?}/${rel:?}"
    parent="$(dirname "$dir/$rel")"
    while [[ "$parent" != "$dir" ]] && rmdir "$parent" 2>/dev/null; do parent="$(dirname "$parent")"; done
  done <<<"$(folder_files "$dir")"
}

# remove_folder <folder> <package folder>: the same, and the folder too unless files of yours are left.
remove_folder() {
  remove_our_files "$1" "$2"
  rm -f "${1:?}/${MARKER:?}"
  rmdir "$1" 2>/dev/null || true
}

# note_kept <folder>: says which files of yours are still in it.
note_kept() {
  local rel
  while IFS= read -r rel; do
    [[ -z "$rel" ]] || info "Kept your file $1/$rel"
  done <<<"$(folder_files "$1")"
}

# copy_folder <package folder> <destination>: copies it in and records each file it wrote.
copy_folder() {
  local src="$1" dest="$2" rel
  mkdir -p "$dest"
  cp -R "$src/." "$dest/"
  {
    printf '%s\n' "$VERSION"
    folder_files "$src" | while IFS= read -r rel; do printf '%s %s\n' "$(sum_of "$src/$rel")" "$rel"; done
  } > "$dest/$MARKER"
}

# place <package path> <destination> <link|copy>
place() {
  local src="$1" dest="$2" mode="$3" blocked path
  if [[ -L "$dest" && "$mode" == "link" && "$(readlink "$dest")" == "$src" ]]; then
    ok "Already linked: $dest"
    return 0
  fi
  if [[ ! -L "$dest" && "$dest" -ef "$src" ]]; then
    info "Left $dest as it is (it is this package's own copy)"
    return 0
  fi
  blocked="$(in_the_way "$src" "$dest" "$mode")"
  [[ -z "$blocked" || "$FORCE" == 1 ]] \
    || fail "$dest already exists and was not installed by this script, or was edited since. Re-run with --force to back it up and replace it."

  mkdir -p "$(dirname "$dest")"
  if [[ -d "$src" ]] && is_managed_folder "$dest"; then
    if [[ "$mode" == "link" ]]; then
      remove_folder "$dest" "$src"
      [[ ! -e "$dest" ]] || backup "$dest"
    else
      while IFS= read -r path; do [[ -z "$path" ]] || backup "$path"; done <<<"$blocked"
      remove_our_files "$dest" "$src"
      note_kept "$dest"
    fi
  elif [[ -n "$blocked" ]]; then
    backup "$dest"
  elif [[ -L "$dest" ]]; then
    [[ "$dest" -ef "$src" ]] || info "$dest was linked to $(readlink "$dest")"
    rm -f "${dest:?}"
  elif [[ -e "$dest" ]]; then
    rm -f "${dest:?}"
  fi

  if [[ "$mode" == "link" ]]; then
    ln -s "$src" "$dest"
    [[ -d "$src" ]] || set_record "$(record_file "$dest")" "$(record_name "$dest")"
    ok "Linked $dest"
  else
    if [[ -d "$src" ]]; then
      copy_folder "$src" "$dest"
    else
      cp "$src" "$dest"
      set_record "$(record_file "$dest")" "$(record_name "$dest")" "$(sum_of "$src")"
    fi
    ok "Copied $dest"
  fi
}

# remove_path <package path> <destination>: removes it only as far as this script put it there.
remove_path() {
  local src="$1" dest="$2"
  [[ -e "$dest" || -L "$dest" ]] || return 0
  if [[ -L "$dest" ]]; then
    if is_our_link "$dest" "$src"; then rm -f "${dest:?}"; ok "Removed $dest"
    else warn "Skipped $(describe "$dest"): not installed by this script"
    fi
  elif [[ "$dest" -ef "$src" ]]; then
    warn "Skipped $dest: it is this package's own copy"
  elif is_managed_folder "$dest"; then
    remove_folder "$dest" "$src"
    if [[ -e "$dest" ]]; then
      ok "Removed this script's files from $dest"
      note_kept "$dest"
    else
      ok "Removed $dest"
    fi
  elif is_our_file "$dest" "$src"; then
    rm -f "${dest:?}"
    set_record "$(record_file "$dest")" "$(record_name "$dest")"
    ok "Removed $dest"
  else
    keep_edited "$dest"
  fi
}

# keep_edited <path>: leaves a file of yours in place on uninstall, and drops any record of it.
keep_edited() {
  warn "Skipped $(describe "$1"): not installed by this script, or edited since"
  set_record "$(record_file "$1")" "$(record_name "$1")"
}

# add_skill_paths <skills-dir>: adds each skill and its destination to the caller's paths array.
add_skill_paths() {
  local skill
  for skill in "${SKILLS[@]}"; do paths+=("$SRC_SKILLS/$skill" "$1/$skill"); done
}

# place_skills <skills-dir> <link|copy>: one entry per skill.
place_skills() {
  local dir="$1" mode="$2" skill
  for skill in "${SKILLS[@]}"; do place "$SRC_SKILLS/$skill" "$dir/$skill" "$mode"; done
  remove_legacy "$dir"
}

# remove_legacy <skills-dir>: drops the pre-2.0 single skill, only if this script installed it.
remove_legacy() {
  local p="$1/$LEGACY_SKILL" src="$SRC_SKILLS/$LEGACY_SKILL"
  [[ -e "$p" || -L "$p" ]] || return 0
  if is_managed_folder "$p"; then remove_folder "$p" "$src"
  elif [[ -L "$p" ]] && is_our_link "$p" "$src"; then rm -f "${p:?}"
  fi
  if [[ -e "$p" || -L "$p" ]]; then
    warn "Left $(describe "$p") in place (not installed by this script, or edited since). Remove it to avoid loading the old skill twice."
  else
    ok "Removed the old single skill $p (replaced by the skills above)"
  fi
}

# remove_skills <skills-dir>: removes managed skills, including the pre-2.0 one.
remove_skills() {
  local skill
  for skill in "${SKILLS[@]}" "$LEGACY_SKILL"; do remove_path "$SRC_SKILLS/$skill" "$1/$skill"; done
}

# is_our_playbook_skill <path>, is_our_playbook_agent <path> <skill path>: true only for a Playbook
# that this script installed. The Playbook's own installer puts the same files in the same places,
# so matching text is not enough: a link must point here, and a copy must be on record.
is_our_playbook_skill() {
  if [[ -L "$1" ]]; then [[ "$(readlink "$1")" == "$SRC_PLAYBOOK_SKILL" ]]; else is_managed_folder "$1"; fi
}
is_our_playbook_agent() {
  local agent="$1" skill="$2"
  if [[ -L "$agent" ]]; then [[ "$(readlink "$agent")" == "$SRC_PLAYBOOK_AGENT" ]]; return; fi
  [[ -f "$agent" ]] || return 1
  recorded "$(record_file "$agent")" "$(sum_of "$agent")" "$(record_name "$agent")" && return 0
  # Versions up to 2.1.9 recorded only the skill next to it, with a marker that lists no files.
  is_managed_folder "$skill" && ! grep -qE '^[0-9]+ [0-9]+ ' "$skill/$MARKER" && is_our_file "$agent" "$SRC_PLAYBOOK_AGENT"
}

# place_playbook <skills-dir> <agents-dir or ""> <link|copy>: the Playbook skill and agent.
# One that this script did not install, or that you edited, is kept unless --force is given.
place_playbook() {
  [[ "$PLAYBOOK" == 1 ]] || return 0
  local skill="$1/$PLAYBOOK_SKILL" agent="${2:+$2/$PLAYBOOK_AGENT_FILE}" mode="$3" agent_ours=0
  local why="not installed by this script, or edited since; --force backs it up and replaces it"
  # Checked first, because installing the skill replaces the marker this may depend on.
  if [[ -n "$agent" ]]; then
    if [[ ! -e "$agent" && ! -L "$agent" ]] || is_our_playbook_agent "$agent" "$skill"; then agent_ours=1; fi
  fi
  if [[ "$FORCE" == 1 ]] || [[ ! -e "$skill" && ! -L "$skill" ]] \
    || { is_our_playbook_skill "$skill" && [[ -z "$(in_the_way "$SRC_PLAYBOOK_SKILL" "$skill" "$mode")" ]]; }; then
    place "$SRC_PLAYBOOK_SKILL" "$skill" "$mode"
  else
    info "Kept the iOS Playbook already at $skill ($why)"
  fi
  [[ -n "$agent" ]] || return 0
  if [[ "$FORCE" == 1 || "$agent_ours" == 1 ]]; then
    place "$SRC_PLAYBOOK_AGENT" "$agent" "$mode"
  else
    info "Kept the iOS Playbook agent already at $agent ($why)"
  fi
}

# remove_playbook <skills-dir> <agents-dir or "">: removes the Playbook only where this script put it.
remove_playbook() {
  local skill="$1/$PLAYBOOK_SKILL" agent="${2:+$2/$PLAYBOOK_AGENT_FILE}"
  if [[ -n "$agent" ]] && [[ -e "$agent" || -L "$agent" ]]; then
    if is_our_playbook_agent "$agent" "$skill"; then remove_path "$SRC_PLAYBOOK_AGENT" "$agent"; else keep_edited "$agent"; fi
  fi
  if [[ -e "$skill" || -L "$skill" ]]; then
    if is_our_playbook_skill "$skill"; then remove_path "$SRC_PLAYBOOK_SKILL" "$skill"
    else warn "Skipped $(describe "$skill"): not installed by this script"
    fi
  fi
}

# --- The managed block in .github/copilot-instructions.md
# Marker lines are matched with surrounding spaces and a carriage return ignored. A marker named
# inside a sentence is text, not a marker.

BLOCK_HELP="Nothing was changed. Fix the $BLOCK_START and $BLOCK_END lines by hand, then run this again."

trim_trailing_blank() {
  LC_ALL=C awk '{ lines[NR] = $0 } END { n = NR; while (n > 0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i = 1; i <= n; i++) print lines[i] }' "$1"
}

# block_state <file>: the number of blocks, or a description of what is wrong with the markers.
block_state() {
  LC_ALL=C awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    { t = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", t) }
    bad != "" { next }
    t == s { if (open) bad = "a second start marker on line " NR " before the block from line " open " ends"; open = NR; n++ }
    t == e { if (!open) bad = "an end marker on line " NR " with no start marker"; open = 0 }
    END {
      if (bad == "" && open) bad = "a start marker on line " open " with no end marker"
      if (bad != "") print bad; else print n + 0
    }
  ' "$1"
}

# check_block <file>: warns and returns 1 if the markers do not pair up, because there is then no
# way to tell the managed block from your text.
check_block() {
  local state
  [[ -f "$1" ]] || return 0
  state="$(block_state "$1")"
  [[ "$state" == *[!0-9]* ]] || return 0
  warn "$1 has $state."
  return 1
}

# block_text <file> <n>: the nth block, markers included.
block_text() {
  LC_ALL=C awk -v s="$BLOCK_START" -v e="$BLOCK_END" -v want="$2" '
    { t = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", t) }
    t == s { n++; inside = 1; if (n == want) print s; next }
    t == e { if (inside && n == want) print e; inside = 0; next }
    inside && n == want { print }
  ' "$1"
}

# block_edited <file>: true if a block holds text that no install wrote. Run check_block first.
block_edited() {
  local file="$1" count i sum
  [[ -f "$file" ]] || return 1
  count="$(block_state "$file")"
  for ((i = 1; i <= count; i++)); do
    sum="$(block_text "$file" "$i" | LC_ALL=C tr -d '\r' | cksum)"
    [[ "$sum" == "$(sum_of "$SRC_BLOCK")" ]] && continue
    recorded "$(dirname "$file")/$MARKER" "$sum" "$(basename "$file")" && continue
    shipped_before "$sum" "${SRC_BLOCK#"$SCRIPT_DIR"/}" && continue
    return 0
  done
  return 1
}

# strip_block <file>: the file without its blocks. Run check_block first.
strip_block() {
  LC_ALL=C awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    { t = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", t) }
    t == s { skip = 1; next }
    t == e { skip = 0; next }
    !skip { print }
  ' "$1"
}

merge_block() {
  local file="$1" tmp
  mkdir -p "$(dirname "$file")"
  touch "$file"
  if block_edited "$file"; then backup "$file" copy; fi
  tmp="$(mktemp)"
  strip_block "$file" > "$tmp"
  trim_trailing_blank "$tmp" > "$tmp.trim"
  if [[ -s "$tmp.trim" ]]; then
    { cat "$tmp.trim"; printf '\n'; cat "$SRC_BLOCK"; } > "$file"
  else
    cat "$SRC_BLOCK" > "$file"
  fi
  rm -f "${tmp:?}" "${tmp:?}.trim"
  set_record "$(dirname "$file")/$MARKER" "$(basename "$file")" "$(sum_of "$SRC_BLOCK")"
  ok "Updated managed block in $file"
}

remove_block() {
  local file="$1" tmp
  [[ -f "$file" && "$(block_state "$file")" != 0 ]] || return 0
  if block_edited "$file"; then
    warn "Left the managed block in $file, because it was edited since it was installed"
    set_record "$(dirname "$file")/$MARKER" "$(basename "$file")"
    return 0
  fi
  tmp="$(mktemp)"
  strip_block "$file" > "$tmp"
  trim_trailing_blank "$tmp" > "$tmp.trim"
  if [[ ! -s "$tmp.trim" && ! -L "$file" ]]; then
    rm -f "${file:?}"
    ok "Removed $file (it only contained the managed block)"
  else
    cat "$tmp.trim" > "$file"
    ok "Removed managed block from $file"
  fi
  rm -f "${tmp:?}" "${tmp:?}.trim"
  set_record "$(dirname "$file")/$MARKER" "$(basename "$file")"
}

install_personal() {
  check_sources
  local mode="link"
  [[ "$COPY_MODE" == 1 ]] && mode="copy"
  echo "Installing personal skills and agent ($mode mode)"
  local paths=()
  add_skill_paths "$HOME/.copilot/skills"
  paths+=("$SRC_AGENT" "$HOME/.copilot/agents/$AGENT_FILE")
  if [[ "$ALSO_CLAUDE" == 1 ]]; then
    add_skill_paths "$HOME/.claude/skills"
    paths+=("$SRC_AGENT" "$HOME/.claude/agents/$AGENT_FILE")
  fi
  preflight "$mode" "${paths[@]}"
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
  local block_file="$repo/.github/copilot-instructions.md" paths=()
  check_block "$block_file" || fail "$BLOCK_HELP"
  add_skill_paths "$repo/.github/skills"
  [[ "$ALSO_CLAUDE" == 0 ]] || add_skill_paths "$repo/.claude/skills"
  paths+=("$SRC_AGENT" "$repo/.github/agents/$AGENT_FILE")
  paths+=("$SRC_INSTRUCTIONS" "$repo/.github/instructions/swift.instructions.md")
  preflight copy "${paths[@]}"
  place_skills "$repo/.github/skills" copy
  place "$SRC_AGENT" "$repo/.github/agents/$AGENT_FILE" copy
  place_playbook "$repo/.github/skills" "$repo/.github/agents" copy
  place "$SRC_INSTRUCTIONS" "$repo/.github/instructions/swift.instructions.md" copy
  merge_block "$block_file"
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
  local home
  echo "Removing personal install"
  for home in "$HOME/.copilot" "$HOME/.claude"; do
    remove_skills "$home/skills"
    remove_playbook "$home/skills" "$home/agents"
    remove_path "$SRC_AGENT" "$home/agents/$AGENT_FILE"
  done
}

uninstall_project() {
  local repo="${1:-}" block_file
  [[ -n "$repo" && -d "$repo" ]] || fail "Provide a repository path: ./install.sh uninstall-project /path/to/repo"
  repo="$(cd "$repo" && pwd)"
  block_file="$repo/.github/copilot-instructions.md"
  echo "Removing project install from $repo/.github"
  check_block "$block_file" || fail "$BLOCK_HELP"
  remove_playbook "$repo/.github/skills" "$repo/.github/agents"
  remove_playbook "$repo/.claude/skills" ""
  remove_skills "$repo/.github/skills"
  remove_skills "$repo/.claude/skills"
  remove_path "$SRC_AGENT" "$repo/.github/agents/$AGENT_FILE"
  remove_path "$SRC_INSTRUCTIONS" "$repo/.github/instructions/swift.instructions.md"
  remove_block "$block_file"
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
    check_block "$repo/.github/copilot-instructions.md" || true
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
