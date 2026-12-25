#!/usr/bin/env bash
# Weekly check for guidance that may have gone stale. Prints a Markdown report.
#
#   scripts/watch.sh              check Swift Evolution proposals and links
#   scripts/watch.sh --no-links   skip the link check
#
# It looks at:
#   - every SE-NNNN proposal the skill cites, against the Swift Evolution metadata.
#     A cited proposal that was rejected, withdrawn or returned for revision, or that
#     can't be found, is a finding, unless every line that cites it already says so.
#   - every https link in the skill, agent, instructions and README. A link that
#     doesn't answer, or answers 404 or another error, is a finding.
#
# Exit codes: 0 nothing to fix, 2 findings in the report, 1 the check itself failed.
#
# Environment (used by tests):
#   EVOLUTION_JSON     read the metadata from this file instead of downloading it
#   EVOLUTION_URL      where to download it (default: the Swift Evolution v1 file)
#   LINK_CHECK_CMD     command that gets a URL as $1 and prints its HTTP status
#   WATCH_ROOT         repository to check (default: this one)

set -euo pipefail

ROOT="${WATCH_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
EVOLUTION_URL="${EVOLUTION_URL:-https://download.swift.org/swift-evolution/v1/evolution.json}"
check_links=1

case "${1:-}" in
  "") ;;
  --no-links) check_links=0 ;;
  -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) printf 'Unknown option: %s\n' "$1" >&2; exit 1 ;;
esac

command -v jq >/dev/null || { printf 'jq is required\n' >&2; exit 1; }

sources=("$ROOT/skills" "$ROOT/agents" "$ROOT/instructions" "$ROOT/rules")
findings=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

printf '# Weekly update check\n\n'
printf 'Things in the skill that may need a new look. This issue updates itself each week and closes when the list is empty.\n\n'

# Swift Evolution
if [[ -n "${EVOLUTION_JSON:-}" ]]; then
  cp "$EVOLUTION_JSON" "$tmp/evolution.json"
elif ! curl -fsSL --retry 2 -m 60 -o "$tmp/evolution.json" "$EVOLUTION_URL"; then
  printf 'Could not download %s\n' "$EVOLUTION_URL" >&2
  exit 1
fi
jq -e '.proposals | type == "array"' "$tmp/evolution.json" >/dev/null 2>&1 \
  || { printf 'Swift Evolution metadata has no proposals list\n' >&2; exit 1; }

cited="$(grep -rhoE 'SE-[0-9]{4}' "${sources[@]}" 2>/dev/null | sort -u || true)"
# id <tab> state <tab> title, with any leading dot removed from the state
jq -r '.proposals[] | [.id, ((.status.state // "unknown") | ltrimstr(".")), .title] | @tsv' \
  "$tmp/evolution.json" >"$tmp/states.tsv"

problems=""
noted=""
watching=""
count=0
while IFS= read -r id; do
  [[ -z "$id" ]] && continue
  count=$((count + 1))
  row="$(awk -F'\t' -v id="$id" '$1 == id { print; exit }' "$tmp/states.tsv")"
  where="$(grep -rlF "$id" "${sources[@]}" | sed "s#^$ROOT/##" | sort -u | paste -sd, - | sed 's/,/, /g')"
  if [[ -z "$row" ]]; then
    problems+="- **$id** is not in the Swift Evolution metadata. Cited in: $where"$'\n'
    continue
  fi
  state="$(cut -f2 <<<"$row")"
  title="$(cut -f3 <<<"$row")"
  case "$state" in
    rejected|withdrawn|returnedForRevision|error)
      # A proposal the skill already calls rejected (or withdrawn, or returned)
      # on every line that names it needs no new look.
      case "$state" in
        rejected) word="rejected" ;;
        withdrawn) word="withdrawn" ;;
        returnedForRevision) word="returned" ;;
        *) word="" ;;
      esac
      lines="$(grep -rhF "$id" "${sources[@]}" || true)"
      if [[ -n "$word" && -n "$lines" ]] && ! grep -viqF "$word" <<<"$lines"; then
        noted+="- $id ($title): \`$state\`, and the skill already says so"$'\n'
      else
        problems+="- **$id** ($title) is now \`$state\`. Cited in: $where"$'\n'
      fi ;;
    implemented) ;;
    *)
      watching+="- $id ($title): \`$state\`"$'\n' ;;
  esac
done <<<"$cited"

printf '## Swift Evolution\n\n'
printf 'Checked %d cited proposals.\n\n' "$count"
if [[ -n "$problems" ]]; then
  findings=1
  printf '%s\n' "$problems"
else
  printf 'No cited proposal was rejected, withdrawn or returned.\n\n'
fi
if [[ -n "$noted" ]]; then
  printf 'Already marked in the skill, so nothing to change:\n\n%s\n' "$noted"
fi
if [[ -n "$watching" ]]; then
  printf 'Not implemented yet, so the guidance may change when they ship:\n\n%s\n' "$watching"
fi

# Links
if [[ $check_links -eq 1 ]]; then
  link_status() {
    if [[ -n "${LINK_CHECK_CMD:-}" ]]; then
      $LINK_CHECK_CMD "$1"
      return
    fi
    local code
    code="$(curl -sS -o /dev/null -w '%{http_code}' -L -I -m 20 "$1" 2>/dev/null || true)"
    # Some servers refuse HEAD; ask again with GET before calling it broken.
    if [[ -z "$code" || "$code" == "000" || "$code" -ge 400 ]]; then
      code="$(curl -sS -o /dev/null -w '%{http_code}' -L -m 30 "$1" 2>/dev/null || true)"
    fi
    printf '%s' "${code:-000}"
  }

  grep -rhoE 'https://[^][()<>"`'"'"'[:space:]]+' "${sources[@]}" "$ROOT/README.md" 2>/dev/null \
    | sed -E 's/[.,;:]+$//' | grep -E '^https://[^/]+\.[a-z]+(/|$)' \
    | grep -vE '<|\{|example\.(com|org)' | sort -u >"$tmp/links.txt" || true
  broken=""
  total=0
  while IFS= read -r url; do
    [[ -z "$url" ]] && continue
    total=$((total + 1))
    code="$(link_status "$url")"
    if [[ ! "$code" =~ ^[0-9]+$ || "$code" == "000" || "$code" -ge 400 ]]; then
      broken+="- $url answered \`${code:-000}\`"$'\n'
    fi
  done <"$tmp/links.txt"
  printf '## Links\n\n'
  printf 'Checked %d links.\n\n' "$total"
  if [[ -n "$broken" ]]; then
    findings=1
    printf '%s\n' "$broken"
  else
    printf 'Every link answered.\n\n'
  fi
fi

if [[ $findings -eq 1 ]]; then
  exit 2
fi
exit 0
