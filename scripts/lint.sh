#!/usr/bin/env bash
# Checks the package for mistakes the tests don't catch:
#   - SKILL.md name and description follow the Agent Skills limits
#   - the agent and the instructions file have their front matter
#   - every reference file is routed from SKILL.md and the agent, and every route exists
#   - relative links in the README, SKILL.md and the references point at real files
#   - the newest CHANGELOG heading matches the version in install.sh
#   - the README version line and the website show that version and the reference count
#
#   scripts/lint.sh            lint this repository
#   LINT_ROOT=<dir> scripts/lint.sh   lint another copy (used by tests)

set -euo pipefail

ROOT="${LINT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SKILL_DIR="$ROOT/skills/ios-swift-master"
SKILL="$SKILL_DIR/SKILL.md"
AGENT="$ROOT/agents/ios-swift-master.agent.md"
INSTR="$ROOT/instructions/swift.instructions.md"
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

for f in "$SKILL" "$AGENT" "$INSTR"; do
  [[ -f "$f" ]] || { err "missing ${f#"$ROOT"/}"; }
done
[[ $errors -eq 0 ]] || exit 1

# 1. Skill front matter
name="$(front "$SKILL" name)"
desc="$(front "$SKILL" description)"
if [[ ! "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ || ${#name} -gt 64 ]]; then
  err "SKILL.md name '$name' must be lowercase letters, digits and single hyphens, 64 characters at most"
elif [[ "$name" != "$(basename "$SKILL_DIR")" ]]; then
  err "SKILL.md name '$name' does not match its folder $(basename "$SKILL_DIR")"
else
  ok "skill name $name"
fi
if [[ -z "$desc" ]]; then
  err "SKILL.md has no description"
elif [[ ${#desc} -gt 1024 ]]; then
  err "SKILL.md description is ${#desc} characters; the limit is 1024"
else
  ok "skill description ${#desc}/1024 characters"
fi

# 2. Agent and instructions front matter
[[ -n "$(front "$AGENT" name)" && -n "$(front "$AGENT" description)" ]] \
  && ok "agent front matter" || err "agent file needs name and description in its front matter"
[[ -n "$(front "$INSTR" applyTo)" ]] \
  && ok "instructions applyTo" || err "swift.instructions.md needs applyTo in its front matter"

# 3. Routing: every reference routed from both, every route exists
routed_skill="$(grep -oE '\(references/[A-Za-z0-9._-]+\.md\)' "$SKILL" | tr -d '()' | sed 's#^references/##' | sort -u)"
routed_agent="$(grep -E '^\|' "$AGENT" | grep -oE '`[A-Za-z0-9._-]+\.md`' | tr -d '`' | sort -u)"
count=0
before=$errors
for ref in "$SKILL_DIR"/references/*.md; do
  [[ -e "$ref" ]] || continue
  count=$((count + 1))
  base="$(basename "$ref")"
  grep -qxF "$base" <<<"$routed_skill" || err "references/$base is not in the SKILL.md routing table"
  grep -qxF "$base" <<<"$routed_agent" || err "references/$base is not in the agent's knowledge table"
done
while IFS= read -r base; do
  [[ -z "$base" ]] && continue
  [[ -f "$SKILL_DIR/references/$base" ]] || err "SKILL.md routes to missing references/$base"
done <<<"$routed_skill"
while IFS= read -r base; do
  [[ -z "$base" ]] && continue
  [[ -f "$SKILL_DIR/references/$base" ]] || err "the agent routes to missing references/$base"
done <<<"$routed_agent"
[[ $count -gt 0 ]] || err "no reference files found"
[[ $errors -eq $before ]] && ok "$count reference files routed from SKILL.md and the agent"

# 4. Relative links resolve
link_files=("$ROOT/README.md" "$SKILL" "$SKILL_DIR"/references/*.md)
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

# 5. CHANGELOG matches install.sh
version="$(awk -F'"' '/^VERSION=/{print $2; exit}' "$ROOT/install.sh" | awk '{print $1}')"
top="$(awk '/^## /{print $2; exit}' "$ROOT/CHANGELOG.md")"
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
  site="$ROOT/docs/index.html"
  if [[ -f "$site" ]]; then
    site_version="$(grep -oE 'class="eyebrow">v[0-9]+\.[0-9]+\.[0-9]+' "$site" | head -n 1 | sed 's/.*>v//' || true)"
    site_refs="$(grep -oE '<strong>[0-9]+</strong><span>focused references' "$site" | head -n 1 | grep -oE '[0-9]+' | head -n 1 || true)"
    [[ -z "$site_version" || "$site_version" == "$version" ]] \
      || err "docs/index.html shows v$site_version but install.sh VERSION is $version"
    [[ -z "$site_refs" || "$site_refs" == "$count" ]] \
      || err "docs/index.html says $site_refs focused references but there are $count"
  fi
  [[ -z "$readme_version" || "$readme_version" == "$version" ]] && ok "README and website match $version and $count references"
fi

if [[ $errors -gt 0 ]]; then
  printf 'Lint failed with %d error(s).\n' "$errors" >&2
  exit 1
fi
printf 'Lint passed.\n'
