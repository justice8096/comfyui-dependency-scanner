#!/usr/bin/env bash
# Builds the Anthropic directory edition into dist/directory and checks it.
# Usage: bash .github/scripts/build-directory.sh [--expect-version X.Y.Z]
# Needs only git and the usual shell tools. Installs nothing.
set -euo pipefail

expect=""
if [ "${1:-}" = "--expect-version" ]; then expect="${2:-}"; fi

cd "$(git rev-parse --show-toplevel)"
out="dist/directory"
list="directory/include.txt"
fail() { echo "build-directory: $*" >&2; exit 1; }

[ -f "$list" ] || fail "$list is missing"
rm -rf "$out"
mkdir -p "$out"

# 1. Copy the tracked files named in the include list. Text gets LF endings.
#    A line that starts with ! names a path to leave out.
excludes=()
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  case "$line" in '!'*) excludes+=("${line#!}") ;; esac
done < "$list"
skip_file() {
  local f="$1" e
  for e in "${excludes[@]:-}"; do
    [ -n "$e" ] || continue
    case "$f" in "$e"|"$e"/*) return 0 ;; esac
  done
  return 1
}
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  case "$line" in ''|'#'*|'!'*) continue ;; esac
  src="${line%% -> *}"
  dest="$src"
  case "$line" in *' -> '*) dest="${line##* -> }" ;; esac
  case "$dest" in /*|*..*) fail "bad destination: $dest" ;; esac
  found=0
  while IFS= read -r f; do
    found=1
    if skip_file "$f"; then continue; fi
    rel="${f#"$src"}"
    rel="${rel#/}"
    target="$out/$dest"
    if [ -n "$rel" ]; then target="$target/$rel"; fi
    mkdir -p "$(dirname "$target")"
    case "$f" in
      *.md|*.json|*.txt|*.svg|LICENSE|*/LICENSE) tr -d '\r' < "$f" > "$target" ;;
      *) cp "$f" "$target" ;;
    esac
  done < <(git ls-files -- "$src")
  [ "$found" = 1 ] || fail "no tracked file under: $src"
done < "$list"

# 1b. Remove sections the edition must not carry. Each line: file :: Heading
if [ -f directory/drop-sections.txt ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in ''|'#'*) continue ;; esac
    file="${line%% :: *}"
    heading="${line##* :: }"
    [ -f "$out/$file" ] || fail "drop-sections: no such file in the edition: $file"
    grep -qxF "## $heading" "$out/$file" || fail "drop-sections: heading '$heading' not found in $file"
    awk -v h="## $heading" '$0 == h { skip = 1; next } skip && /^## / { skip = 0 } !skip { print }' "$out/$file" > "$out/$file.tmp"
    mv "$out/$file.tmp" "$out/$file"
  done < directory/drop-sections.txt
fi

# 2. Manifest.
manifest="$out/.claude-plugin/plugin.json"
[ -f "$manifest" ] || fail "no .claude-plugin/plugin.json in the edition"
field() { sed -n "s/^[[:space:]]*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$manifest" | head -n 1; }
name="$(field name)"
version="$(field version)"
[ -n "$name" ] || fail "manifest has no name"
[ -n "$version" ] || fail "manifest has no version"
if [ -n "$expect" ] && [ "$expect" != "$version" ]; then fail "version is $version, expected $expect"; fi
echo "$name" | grep -Eq '^[a-z0-9]([a-z0-9-]{0,62}[a-z0-9])?$' || fail "bad plugin name: $name"
case "$name" in
  claude-*|anthropic-*|anthropics-*|cc-plugin-*|claude|anthropic|anthropics|claude-code|claude-mods)
    fail "plugin name '$name' is reserved: it reads as one of Anthropic's own" ;;
esac
if LC_ALL=C grep -q "$(printf '[^\t -~]')" "$manifest"; then fail "manifest has text that is not plain ASCII"; fi

# 3. Files: allowed types, size, count.
count=0
while IFS= read -r f; do
  count=$((count + 1))
  base="$(basename "$f")"
  case "$base" in
    package.json|package-lock.json|.mcp.json|hooks.json|CLAUDE.md|.DS_Store|Thumbs.db|desktop.ini)
      fail "file not allowed in the edition: $f" ;;
  esac
  case "$base" in
    *.md|*.json|*.txt|*.png|*.jpg|*.jpeg|*.gif|*.webp|*.svg|LICENSE) ;;
    *) fail "file type not allowed in the edition: $f" ;;
  esac
  size="$(wc -c < "$f")"
  [ "$size" -le 262144 ] || fail "file over 256 KiB: $f"
done < <(find "$out" -type f | sort)
[ "$count" -le 512 ] || fail "more than 512 files"
[ -f "$out/LICENSE" ] || fail "no LICENSE in the edition"
[ -f "$out/README.md" ] || fail "no README.md in the edition"
words="$(awk '/^```/ { code = !code; next } !code { n += NF } END { print n + 0 }' "$out/README.md")"
[ "$words" -ge 40 ] || fail "README has $words words outside code blocks; 40 are needed"

# 4. Skills and commands: place, name, front matter, tool lists.
skills=0
while IFS= read -r f; do
  rel="${f#"$out"/}"
  case "$rel" in
    skills/*/SKILL.md) ;;
    *) fail "SKILL.md in the wrong place: $rel" ;;
  esac
  skills=$((skills + 1))
  dir="$(basename "$(dirname "$f")")"
  grep -qx "name: $dir" "$f" || fail "$rel: front matter name must be '$dir'"
done < <(find "$out" -name SKILL.md | sort)
[ "$skills" -ge 1 ] || fail "no skill in the edition"

while IFS= read -r f; do
  rel="${f#"$out"/}"
  [ "$(head -n 1 "$f")" = "---" ] || fail "$rel: no front matter"
  grep -Eq '^description: ".+"$' "$f" || fail "$rel: description must be one double-quoted line"
  if grep -Eiq '^allowed-?tools:' "$f"; then
    grep -Eq '^allowed-tools: \[(Read|Grep|Glob|LS)(, (Read|Grep|Glob|LS))*\]$' "$f" \
      || fail "$rel: allowed-tools may list only Read, Grep, Glob, LS"
  fi
done < <(find "$out" -type f \( -path "$out/skills/*/SKILL.md" -o -path "$out/commands/*.md" \) | sort)

# 5. Text the directory refuses from a publisher that is not Verified.
patterns='\$\{CLAUDE_PLUGIN_ROOT\}|\bnpx\b|\bnpm (install|i|ci|run)\b|\bpip3? install\b|\bcurl\b|\bwget\b|mcpServers'
if grep -rnE --include='*.md' "$patterns" "$out"; then
  fail "the lines above hold text the directory edition must not carry"
fi
if [ -f directory/forbidden.txt ]; then
  while IFS= read -r pattern || [ -n "$pattern" ]; do
    pattern="${pattern%$'\r'}"
    case "$pattern" in ''|'#'*) continue ;; esac
    if grep -rnE --include='*.md' -- "$pattern" "$out"; then
      fail "the lines above match a forbidden pattern: $pattern"
    fi
  done < directory/forbidden.txt
fi

echo "Directory edition: $name $version, $count files, $skills skill(s). Gate passed."
