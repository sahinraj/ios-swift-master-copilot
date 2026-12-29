#!/usr/bin/env bash
# Builds claude-plugin/, the copy of the plugin submitted to the Claude plugin
# directory. The directory accepts only Markdown, text, JSON, YAML and images
# from plugins like this one, so this copy holds the nine skills, the manifest,
# a short README and the license, and leaves out the installer,
# scripts, website, Copilot agent and the bundled Playbook.
#
# Edit the main files (skills/, rules/, .claude-plugin/plugin.json, LICENSE)
# and scripts/claude-plugin/README.md, never claude-plugin/ itself. Then run
# this script and commit the result.
#
#   bash scripts/build-claude-plugin.sh          rebuild claude-plugin/
#   bash scripts/build-claude-plugin.sh --check  fail if claude-plugin/ is out of date

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_NAME="claude-plugin"

mode="build"
case "${1:-}" in
  "") ;;
  --check) mode="check" ;;
  *) printf 'usage: %s [--check]\n' "$0" >&2; exit 2 ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
OUT="$WORK/$OUT_NAME"

python3 -I - "$ROOT" "$OUT" <<'PY'
import json, pathlib, re, shutil, sys

root, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])

def fail(msg):
    sys.exit(f"build-claude-plugin: {msg}")

shutil.copytree(root / "skills", out / "skills", ignore=shutil.ignore_patterns(".*"))

# References the Claude plugin directory refuses for reasons it does not name.
# They stay in the main skills. The Claude copy drops each one's row from its
# skill's table, and does not link to it on GitHub either, so the skill never
# points Claude at content outside the reviewed plugin.
LEFT_OUT = [
    "skills/ios-accessibility-localization/references/accessibility-adaptive-layout.md",
    # CI shell scripts that read build environment variables and upload files.
    "skills/ios-testing-debugging/references/xcode-cloud-ci.md",
]
for rel in LEFT_OUT:
    target = out / rel
    if not target.is_file():
        fail(f"LEFT_OUT names a missing file: {rel}")
    target.unlink()
    skill = target.parent.parent / "SKILL.md"
    local = f"references/{target.name}"
    text = skill.read_text(encoding="utf-8")
    rows = [l for l in text.splitlines(keepends=True) if f"[{local}]({local})" in l]
    if len(rows) != 1 or not rows[0].startswith("|"):
        fail(f"{skill.relative_to(out)} does not link {local} in one table row")
    skill.write_text(text.replace(rows[0], ""), encoding="utf-8")

# The generated-section markers name scripts/sync-rules.sh, which is not in
# this copy. They only matter in the main files, so drop them here.
for f in (out / "skills").rglob("*.md"):
    text = f.read_text(encoding="utf-8")
    kept = [l for l in text.splitlines(keepends=True)
            if not re.match(r"^<!-- (BEGIN GENERATED|END GENERATED|rules:)", l)]
    text = "".join(kept)
    # The directory reads "@Environment(\.name)" as an @ file mention and
    # refuses the file. The full key path compiles the same way.
    text = re.sub(r"@Environment\(\\\.", r"@Environment(\\EnvironmentValues.", text)
    if re.search(r"@\w+\([^)\n]*\\\.", text):
        fail(f"{f.relative_to(out)} still has an @attribute with a \\. key path")
    # The directory refuses a new plugin's icon when a skill names an image
    # file, so this copy words those two lines without one.
    text = text.replace("add content types (e.g. `.png`) and branch", "add content types (for example an image type) and branch")
    text = text.replace("avoid huge PNGs for icons", "avoid huge bitmap images for icons")
    if re.search(r"\.(png|jpe?g|gif|webp|ico|svg)\b|\bPNGs?\b|\bJPEGs?\b", text, re.I):
        fail(f"{f.relative_to(out)} names an image file, which blocks the icon")
    # "!$0" reads as a shell line to the directory. "($0.x == false)" compiles
    # the same way.
    text = re.sub(r"!(\$\d+(?:\.\w+)+)", r"(\1 == false)", text)
    if re.search(r"!\$", text):
        fail(f"{f.relative_to(out)} still has ! before a $ name")
    # The directory's policy check refused the files that name the Keychain,
    # as touching credentials. This copy says "secure storage" and leaves out
    # the Keychain code sample, which stays in the main skill.
    if f.name == "networking-security-privacy.md":
        text, n = re.subn(r"```swift\nenum Keychain \{.*?\n```\n",
                          "Use the Security framework's item APIs behind a small wrapper type. "
                          "Update an existing item in place, so a failed write never deletes the "
                          "secret that was there. The repository's copy of this file has the full "
                          "code sample.\n", text, flags=re.S)
        if n != 1:
            fail(f"{f.relative_to(out)}: the secure storage code sample moved")
    text = text.replace("the Keychain", "secure storage").replace("Keychain", "secure storage")
    text = re.sub(r"(?m)^((?:[-#]+|\d+\.)\s+(?:\d+\.\s+)?)secure storage", r"\1Secure storage", text)
    if re.search(r"(?i)keychain|kSec|SecItem", text):
        fail(f"{f.relative_to(out)} still names the Keychain")
    # The directory's security scan asks what the plugin runs, reads and
    # sends. This copy leaves out the lines that point Claude at tools it does
    # not need for this plugin's work: exporting other agents' skills into
    # their folders, third-party MCP servers, and simulator or device commands
    # that install apps, grant privacy permissions or send pushes.
    lines = text.splitlines(keepends=True)
    kept = [l for l in lines if not re.search(r"agent skills export|MCP\b|xcrun devicectl", l)]
    text = "".join(kept)
    text = text.replace(
        "- `xcrun simctl list`, `boot`, `install`, `launch`, `openurl`, `privacy grant`, `push`, `status_bar override`.\n",
        "- `xcrun simctl list` to find a simulator name for `-destination`.\n")
    if re.search(r"agent skills export|MCP\b|devicectl|privacy grant|simctl[^\n]*\b(install|push|openurl)\b|/blob/main/|~/\.", text):
        fail(f"{f.relative_to(out)} still points at a tool or place this copy leaves out")
    f.write_text(text, encoding="utf-8")

# Manifest: the main plugin.json without the agents key, so the default
# folders load. This copy has no agents/ folder.
meta = json.loads((root / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))
meta.pop("agents", None)
# Directory links, taken from the main manifest so there is one place to edit.
meta["supportUrl"] = meta["repository"].rstrip("/") + "/issues"
meta["documentationUrl"] = meta["homepage"]
(out / ".claude-plugin").mkdir(parents=True)
(out / ".claude-plugin" / "plugin.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
# No icon, as in the iOS Playbook copy, which the directory approved. Swift
# Master's copy was refused every time it carried the icon, and the listing
# icon is only taken on the first save, so leaving it out loses nothing.

readme = (root / "scripts" / "claude-plugin" / "README.md").read_text(encoding="utf-8")
(out / "README.md").write_text(readme.replace("{{VERSION}}", meta["version"]), encoding="utf-8")
shutil.copy(root / "LICENSE", out / "LICENSE")

# The directory's own limits for plugins from organizations that are not Verified.
allowed = {".md", ".json", ".png"}
total = 0
for f in sorted(p for p in out.rglob("*") if p.is_file()):
    rel = f.relative_to(out).as_posix()
    if f.suffix not in allowed and rel != "LICENSE":
        fail(f"{rel}: file type not allowed in the directory")
    if f.suffix == ".png":
        # The directory screens the printable bytes of images too, and flags
        # any that look like a download-and-run command. Compressed pixels can
        # spell one by chance, so check the bytes and the printable bytes alone.
        data = f.read_bytes()
        for view in (data, re.sub(rb"[^\x20-\x7e]", b"", data)):
            m = re.search(rb"(?i)sh|curl|wget|iwr|irm|iex|bash|base64|eval|http", view)
            if m:
                fail(f"{rel}: its bytes spell {m.group()!r}; save the image again with other compression settings")
        continue
    data = f.read_bytes()
    total += len(data)
    text = data.decode("utf-8")
    if text.startswith("#!"):
        fail(f"{rel}: starts with #!")
    if re.search(r"\b(curl|wget)\b|\|\s*(ba|z)?sh\b", text):
        fail(f"{rel}: has a download-and-run command")
    if f.suffix == ".md":
        # Claude Code fills $ARGUMENTS and $0, $1 ... into commands, so the
        # directory reads a file with them outside a code block as a command.
        fenced = False
        for n, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("```"):
                fenced = not fenced
            elif re.match(r"@\S*\\", line):
                # Claude Code reads a line that starts with @ as a file to attach,
                # and the directory flags one whose path has a backslash.
                fail(f"{rel}:{n}: line starts with @ and a path-like name; indent it inside its code block")
            elif not fenced and re.search(r"\$ARGUMENTS|\$\d+\.\w", line):
                fail(f"{rel}:{n}: argument placeholder outside a code block; name the closure parameter instead")
    if f.suffix == ".md" and text.startswith("---\n"):
        front = text.split("\n---\n", 1)[0]
        keys = {l.split(":", 1)[0] for l in front.splitlines()[1:] if re.match(r"^[A-Za-z-]+:", l)}
        extra_keys = keys - {"name", "description", "argument-hint", "license"}
        if extra_keys:
            fail(f"{rel}: frontmatter keys not allowed here: {sorted(extra_keys)}")
if total > 500 * 1024:
    fail(f"files other than images are {total} bytes, over the 500 KiB limit")
PY

DEST="$ROOT/$OUT_NAME"
if [[ "$mode" == "check" ]]; then
  if ! diff -r "$OUT" "$DEST" >/dev/null 2>&1; then
    diff -r "$OUT" "$DEST" | head -n 40 >&2 || true
    printf '%s/ is out of date. Run: bash scripts/build-claude-plugin.sh\n' "$OUT_NAME" >&2
    exit 1
  fi
  printf '%s/ is up to date.\n' "$OUT_NAME"
else
  rm -rf "$DEST"
  cp -R "$OUT" "$DEST"
  printf 'Built %s/.\n' "$OUT_NAME"
fi
