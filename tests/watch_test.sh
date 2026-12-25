#!/usr/bin/env bash
# Tests scripts/watch.sh offline, with made-up Swift Evolution metadata and a stub link checker.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

# A tiny repository that cites four proposals and two links.
repo="$WORK/repo"
mkdir -p "$repo/skills/s/references" "$repo/agents" "$repo/instructions" "$repo/rules"
cat >"$repo/skills/s/SKILL.md" <<'MD'
Uses SE-0001 and SE-0002. See https://good.sample-docs.net/page and https://gone.sample-docs.net/old.
MD
printf 'Also SE-0003 and SE-0004.\n' >"$repo/skills/s/references/a.md"
printf 'Agent text with SE-0001.\n' >"$repo/agents/a.agent.md"
printf 'Rules.\n' >"$repo/instructions/i.md"
printf 'Rules.\n' >"$repo/rules/rules.md"
printf 'Readme.\n' >"$repo/README.md"

cat >"$WORK/evolution.json" <<'JSON'
{ "proposals": [
  { "id": "SE-0001", "title": "Shipped thing", "status": { "state": "implemented", "version": "6.0" } },
  { "id": "SE-0002", "title": "Pulled thing", "status": { "state": ".withdrawn" } },
  { "id": "SE-0003", "title": "Pending thing", "status": { "state": "activeReview" } }
] }
JSON

stub="$WORK/linkcheck.sh"
cat >"$stub" <<'SH'
#!/usr/bin/env bash
case "$1" in
  *gone*) printf '404' ;;
  *) printf '200' ;;
esac
SH
chmod +x "$stub"

run() {
  set +e
  WATCH_ROOT="$repo" EVOLUTION_JSON="$WORK/evolution.json" LINK_CHECK_CMD="$stub" \
    bash "$ROOT/scripts/watch.sh" "$@" >"$WORK/report.md" 2>"$WORK/err.log"
  status=$?
  set -e
}

run
[[ $status -eq 2 ]] || { cat "$WORK/report.md" "$WORK/err.log" >&2; fail "expected exit 2 with findings, got $status"; }
grep -qF "Checked 4 cited proposals" "$WORK/report.md" || fail "did not count the cited proposals"
grep -qF '**SE-0002** (Pulled thing) is now `withdrawn`' "$WORK/report.md" || fail "did not flag the withdrawn proposal (leading dot not removed?)"
grep -qF 'Cited in: skills/s/SKILL.md' "$WORK/report.md" || fail "did not say where the proposal is cited"
grep -qF '**SE-0004** is not in the Swift Evolution metadata' "$WORK/report.md" || fail "did not flag the missing proposal"
grep -qF 'SE-0003 (Pending thing): `activeReview`' "$WORK/report.md" || fail "did not list the proposal still in review"
if grep -qF 'SE-0001 (' "$WORK/report.md"; then fail "listed an implemented proposal"; fi
grep -qF 'Checked 2 links' "$WORK/report.md" || fail "did not count the links"
grep -qF 'https://gone.sample-docs.net/old answered `404`' "$WORK/report.md" || fail "did not flag the broken link"
if grep -qF 'good.sample-docs.net/page answered' "$WORK/report.md"; then fail "flagged a working link"; fi

# A rejected proposal that the skill already calls rejected is not a finding.
printf 'SE-0005 was rejected; keep using #available.\n' >"$repo/skills/s/references/b.md"
cp "$WORK/evolution.json" "$WORK/evolution.base.json"
jq '.proposals += [{ "id": "SE-0005", "title": "Turned down", "status": { "state": ".rejected" } }]' \
  "$WORK/evolution.base.json" >"$WORK/evolution.json"
run
grep -qF 'SE-0005 (Turned down): `rejected`, and the skill already says so' "$WORK/report.md" \
  || { cat "$WORK/report.md" >&2; fail "did not list the rejected proposal the skill already marks"; }
if grep -qF '**SE-0005**' "$WORK/report.md"; then fail "flagged a rejection the skill already states"; fi
# The same proposal cited somewhere else without saying so is a finding again.
printf 'Use SE-0005 for deployment checks.\n' >"$repo/skills/s/references/c.md"
run
grep -qF '**SE-0005** (Turned down) is now `rejected`' "$WORK/report.md" || fail "missed a rejected proposal cited as if current"
rm -f "$repo/skills/s/references/b.md" "$repo/skills/s/references/c.md"
cp "$WORK/evolution.base.json" "$WORK/evolution.json"

run --no-links
[[ $status -eq 2 ]] || fail "proposal findings should still exit 2 without links"
if grep -qF '## Links' "$WORK/report.md"; then fail "--no-links still checked links"; fi

# Nothing to fix: everything implemented, links fine.
cat >"$WORK/evolution.json" <<'JSON'
{ "proposals": [
  { "id": "SE-0001", "title": "A", "status": { "state": "implemented" } },
  { "id": "SE-0002", "title": "B", "status": { "state": "implemented" } },
  { "id": "SE-0003", "title": "C", "status": { "state": "implemented" } },
  { "id": "SE-0004", "title": "D", "status": { "state": "implemented" } }
] }
JSON
sed -i.bak 's#https://gone.sample-docs.net/old#https://good.sample-docs.net/other#' "$repo/skills/s/SKILL.md"
rm -f "$repo/skills/s/SKILL.md.bak"
run
[[ $status -eq 0 ]] || { cat "$WORK/report.md" >&2; fail "expected exit 0 with nothing to fix, got $status"; }
grep -qF 'Every link answered' "$WORK/report.md" || fail "clean report missing the links line"

# Bad metadata is an error, not an empty report.
printf '{"nope": []}' >"$WORK/evolution.json"
run --no-links
[[ $status -eq 1 ]] || fail "expected exit 1 for metadata without proposals, got $status"

printf 'All watch tests passed.\n'
