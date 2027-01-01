#!/usr/bin/env bash
# Checks the package for mistakes the tests don't catch:
#   - each SKILL.md name and description follow the Agent Skills limits
#   - the agent and the instructions file have their front matter
#   - every reference file is routed from its skill's SKILL.md, and every route exists
#   - every skill is in the agent's skills table and in the shared list of skills
#   - relative links in the README, the skills and the references point at real files
#   - the newest CHANGELOG heading matches the version in install.sh
#   - the README version line and the website show that version and the reference count
#   - the copied iOS Agent Playbook has its skill, agent and version
#
#   scripts/lint.sh            lint this repository
#   LINT_ROOT=<dir> scripts/lint.sh   lint another copy (used by tests)

set -euo pipefail

ROOT="${LINT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SKILLS_DIR="$ROOT/skills"
AGENT="$ROOT/agents/ios-swift-master.agent.md"
INSTR="$ROOT/instructions/swift.instructions.md"
WORKFLOW="$ROOT/rules/workflow.md"
errors=0

ok() { printf '  [ok] %s\n' "$*"; }
err() { printf '  [error] %s\n' "$*" >&2; errors=$((errors + 1)); }

# Prints the value of a front matter key (first block between --- lines), without quotes.
front() {
  awk -v key="$2" '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    NR > 1 && index($0, key ":") == 1 {
      v = substr($0, length(key) + 2); sub(/^[[:space:]]+/, "", v); print v; exit
    }
  ' "$1" | sed -e "s/^'\(.*\)'\$/\1/" -e 's/^"\(.*\)"$/\1/'
}

for f in "$AGENT" "$INSTR" "$WORKFLOW"; do
  [[ -f "$f" ]] || { err "missing ${f#"$ROOT"/}"; }
done
SKILL_FILES=()
for f in "$SKILLS_DIR"/*/SKILL.md; do [[ -f "$f" ]] && SKILL_FILES+=("$f"); done
[[ ${#SKILL_FILES[@]} -gt 0 ]] || err "no skills/*/SKILL.md found"
for d in "$SKILLS_DIR"/*/; do
  [[ -d "$d" && ! -f "$d/SKILL.md" ]] && err "skills/$(basename "$d") has no SKILL.md"
done
[[ $errors -eq 0 ]] || exit 1

# 1. Skill front matter
before=$errors
for SKILL in "${SKILL_FILES[@]}"; do
  folder="$(basename "$(dirname "$SKILL")")"
  name="$(front "$SKILL" name)"
  desc="$(front "$SKILL" description)"
  if [[ ! "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ || ${#name} -gt 64 ]]; then
    err "skills/$folder/SKILL.md name '$name' must be lowercase letters, digits and single hyphens, 64 characters at most"
  elif [[ "$name" != "$folder" ]]; then
    err "skills/$folder/SKILL.md name '$name' does not match its folder"
  fi
  if [[ -z "$desc" ]]; then
    err "skills/$folder/SKILL.md has no description"
  elif [[ ${#desc} -gt 1024 ]]; then
    err "skills/$folder/SKILL.md description is ${#desc} characters; the limit is 1024"
  fi
done
[[ $errors -eq $before ]] && ok "${#SKILL_FILES[@]} skills: names match folders, descriptions within 1024 characters"

# 2. Agent and instructions front matter
[[ -n "$(front "$AGENT" name)" && -n "$(front "$AGENT" description)" ]] \
  && ok "agent front matter" || err "agent file needs name and description in its front matter"
[[ -n "$(front "$INSTR" applyTo)" ]] \
  && ok "instructions applyTo" || err "swift.instructions.md needs applyTo in its front matter"

# 3. Routing: every reference routed from its skill, every route exists, every skill listed
count=0
before=$errors
for SKILL in "${SKILL_FILES[@]}"; do
  dir="$(dirname "$SKILL")"; folder="$(basename "$dir")"
  routed="$(grep -oE '\(references/[A-Za-z0-9._-]+\.md\)' "$SKILL" | tr -d '()' | sed 's#^references/##' | sort -u || true)"
  for ref in "$dir"/references/*.md; do
    [[ -e "$ref" ]] || continue
    count=$((count + 1))
    base="$(basename "$ref")"
    grep -qxF "$base" <<<"$routed" || err "skills/$folder/references/$base is not in its SKILL.md routing table"
  done
  while IFS= read -r base; do
    [[ -z "$base" ]] && continue
    [[ -f "$dir/references/$base" ]] || err "skills/$folder/SKILL.md routes to missing references/$base"
  done <<<"$routed"
done
[[ $count -gt 0 ]] || err "no reference files found"
listed_agent="$(grep -E '^\|' "$AGENT" | grep -oE '`[a-z0-9-]+` \|$' | grep -oE '[a-z0-9-]+' | sort -u || true)"
listed_shared="$(grep -oE '^- `[a-z0-9-]+`: ' "$WORKFLOW" | grep -oE '`[a-z0-9-]+`' | tr -d '`' | sort -u || true)"
for SKILL in "${SKILL_FILES[@]}"; do
  folder="$(basename "$(dirname "$SKILL")")"
  grep -qxF "$folder" <<<"$listed_agent" || err "skill $folder is not in the agent's skills table"
  grep -qxF "$folder" <<<"$listed_shared" || err "skill $folder is not in the list of skills in rules/workflow.md"
done
for listed in $listed_agent; do
  [[ -f "$SKILLS_DIR/$listed/SKILL.md" ]] || err "the agent lists a skill that doesn't exist: $listed"
done
for listed in $listed_shared; do
  [[ -f "$SKILLS_DIR/$listed/SKILL.md" ]] || err "rules/workflow.md lists a skill that doesn't exist: $listed"
done
[[ $errors -eq $before ]] && ok "$count reference files routed; ${#SKILL_FILES[@]} skills in the agent and the shared list"

# 4. Relative links resolve
link_files=("$ROOT/README.md" "${SKILL_FILES[@]}" "$SKILLS_DIR"/*/references/*.md)
links=0
before=$errors
for f in "${link_files[@]}"; do
  [[ -f "$f" ]] || continue
  dir="$(dirname "$f")"
  while IFS= read -r target; do
    target="${target%%#*}"
    [[ -z "$target" ]] && continue
    links=$((links + 1))
    [[ -e "$dir/$target" ]] || err "${f#"$ROOT"/} links to missing $target"
  done < <(grep -oE '\]\([^)[:space:]]+\)' "$f" | sed -e 's/^](//' -e 's/)$//' | grep -vE '^([a-zA-Z][a-zA-Z0-9+.-]*:|#|/)' || true)
done
[[ $errors -eq $before ]] && ok "$links relative links resolve"

# 5. CHANGELOG matches install.sh. Changes waiting for the next release may sit above it, under Unreleased.
version="$(awk -F'"' '/^VERSION=/{print $2; exit}' "$ROOT/install.sh" | awk '{print $1}')"
top="$(awk '/^## / && $2 != "Unreleased" {print $2; exit}' "$ROOT/CHANGELOG.md")"
if [[ -z "$version" ]]; then
  err "no VERSION in install.sh"
elif [[ "$top" != "$version" ]]; then
  err "newest CHANGELOG heading is '$top' but install.sh VERSION is $version"
else
  ok "CHANGELOG and install.sh agree on $version"
fi

# 6. README and website show the current version and reference count
if [[ -n "$version" ]]; then
  readme_version="$(grep -oE '^Version [0-9]+\.[0-9]+\.[0-9]+' "$ROOT/README.md" | head -n 1 | awk '{print $2}' || true)"
  if [[ -n "$readme_version" && "$readme_version" != "$version" ]]; then
    err "README says Version $readme_version but install.sh VERSION is $version"
  fi
  grep -F "($count files in all)" "$ROOT/README.md" | grep -F "references/" >/dev/null || err "Update the README reference tree to $count files"
  site="$ROOT/docs/index.html"
  if [[ -f "$site" ]]; then
    site_version="$(grep -oE 'class="eyebrow">v[0-9]+\.[0-9]+\.[0-9]+' "$site" | head -n 1 | sed 's/.*>v//' || true)"
    site_refs="$(grep -oE '<strong>[0-9]+</strong><span>focused references' "$site" | head -n 1 | grep -oE '[0-9]+' | head -n 1 || true)"
    [[ -z "$site_version" || "$site_version" == "$version" ]] \
      || err "docs/index.html shows v$site_version but install.sh VERSION is $version"
    [[ -z "$site_refs" || "$site_refs" == "$count" ]] \
      || err "docs/index.html says $site_refs focused references but there are $count"
    site_skills="$(grep -oE '<strong>[0-9]+</strong><span>focused skills' "$site" | head -n 1 | grep -oE '[0-9]+' | head -n 1 || true)"
    [[ -z "$site_skills" || "$site_skills" == "${#SKILL_FILES[@]}" ]] \
      || err "docs/index.html says $site_skills focused skills but there are ${#SKILL_FILES[@]}"
  fi
  [[ -z "$readme_version" || "$readme_version" == "$version" ]] && ok "README and website match $version and $count references"
fi

# 7. The copied iOS Agent Playbook
PB="$ROOT/playbook"
before=$errors
pb_skill="$PB/skills/ios-playbook/SKILL.md"
pb_agent="$PB/agents/ios-playbook.agent.md"
if [[ ! -f "$pb_skill" || ! -f "$pb_agent" || ! -s "$PB/VERSION" ]]; then
  err "playbook/ needs skills/ios-playbook/SKILL.md, agents/ios-playbook.agent.md and VERSION (run scripts/sync-playbook.sh)"
else
  [[ "$(front "$pb_skill" name)" == "ios-playbook" ]] || err "playbook/skills/ios-playbook/SKILL.md name must be ios-playbook"
  [[ -n "$(front "$pb_skill" description)" ]] || err "playbook/skills/ios-playbook/SKILL.md has no description"
  [[ -n "$(front "$pb_agent" name)" && -n "$(front "$pb_agent" description)" ]] || err "the Playbook agent needs name and description in its front matter"
  for f in "$pb_skill" "$PB"/skills/ios-playbook/references/*.md; do
    [[ -f "$f" ]] || continue
    dir="$(dirname "$f")"
    while IFS= read -r target; do
      target="${target%%#*}"
      [[ -z "$target" ]] && continue
      [[ -e "$dir/$target" ]] || err "${f#"$ROOT"/} links to missing $target"
    done < <(grep -oE '\]\([^)[:space:]]+\)' "$f" | sed -e 's/^](//' -e 's/)$//' | grep -vE '^([a-zA-Z][a-zA-Z0-9+.-]*:|#|/)' || true)
  done
fi
[[ $errors -eq $before ]] && ok "iOS Agent Playbook $(cat "$PB/VERSION" 2>/dev/null) is in playbook/"

if [[ $errors -gt 0 ]]; then
  printf 'Lint failed with %d error(s).\n' "$errors" >&2
  exit 1
fi
printf 'Lint passed.\n'
