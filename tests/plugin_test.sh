#!/usr/bin/env bash
# Checks the Claude Code plugin and marketplace manifests.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLUGIN="$ROOT/.claude-plugin/plugin.json"
MARKET="$ROOT/.claude-plugin/marketplace.json"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

command -v jq >/dev/null || fail "jq is required"
jq -e . "$PLUGIN" >/dev/null || fail "plugin.json is not valid JSON"
jq -e . "$MARKET" >/dev/null || fail "marketplace.json is not valid JSON"

[[ "$(jq -r .name "$PLUGIN")" == "ios-swift-master" ]] || fail "plugin.json name must stay ios-swift-master so existing installs update"
# Claude Code finds skills in skills/<name>/SKILL.md; each folder must match its name.
skills=0
for f in "$ROOT"/skills/*/SKILL.md; do
  skills=$((skills + 1))
  folder="$(basename "$(dirname "$f")")"
  [[ "$(awk -F': *' '/^name:/{print $2; exit}' "$f" | tr -d "\"'")" == "$folder" ]] || fail "skills/$folder/SKILL.md name does not match its folder"
done
[[ "$skills" -gt 1 ]] || fail "expected several skills, found $skills"
[[ ! -e "$ROOT/skills/ios-swift-master" ]] || fail "the old single skill folder is still in the package"

installer_version="$(awk -F'"' '/^VERSION=/{print $2; exit}' "$ROOT/install.sh" | awk '{print $1}')"
[[ "$(jq -r .version "$PLUGIN")" == "$installer_version" ]] || fail "plugin.json version $(jq -r .version "$PLUGIN") does not match install.sh $installer_version"

# The Copilot agent file is not a Claude Code subagent, so the plugin must not load it.
[[ "$(jq -c .agents "$PLUGIN")" == "[]" ]] || fail "plugin.json must set \"agents\": []"

for key in name owner plugins; do
  jq -e "has(\"$key\")" "$MARKET" >/dev/null || fail "marketplace.json is missing $key"
done
jq -e '.plugins[] | select(.name == "ios-swift-master" and .source == "./")' "$MARKET" >/dev/null \
  || fail "marketplace.json must list ios-swift-master with source ./"
jq -e '[.plugins[].name] | length == (unique | length)' "$MARKET" >/dev/null || fail "duplicate plugin names in marketplace.json"
jq -e 'all(.plugins[]; has("name") and has("source") and has("description"))' "$MARKET" >/dev/null \
  || fail "every marketplace entry needs name, source and description"

if command -v claude >/dev/null 2>&1 && [[ -z "${SKIP_CLAUDE_VALIDATE:-}" ]]; then
  (cd "$ROOT" && claude plugin validate . >/dev/null 2>&1) || fail "claude plugin validate failed for the plugin"
  (cd "$ROOT" && claude plugin validate .claude-plugin/marketplace.json >/dev/null 2>&1) || fail "claude plugin validate failed for the marketplace"
fi

printf 'All plugin tests passed.\n'
