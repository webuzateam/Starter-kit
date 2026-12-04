#!/usr/bin/env bash
# Starter Kit: a mechanical check of the knowledge/ base — no AI, no network.
#
# Usage:
#   bash .starter-kit/check-knowledge.sh                check the knowledge base
#   bash .starter-kit/check-knowledge.sh --hash <file>   print a file's sha256 for the source_sha256 field
#
# Exit codes: 0 — no findings; 1 — findings (they do not block a commit); 2 — usage error.
# Works with bash 3.2 (macOS), Linux and Git Bash (Windows).

hash_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -- "$1" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -- "$1" | cut -d' ' -f1
  else
    return 1
  fi
}

case "$1" in
  "") ;;
  --hash)
    [ -f "$2" ] || { echo "File not found: $2" >&2; exit 2; }
    hash_file "$2" || { echo "Neither sha256sum nor shasum is available" >&2; exit 2; }
    exit 0 ;;
  -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
  *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd) || exit 2
cd "$root" || exit 2

kb=knowledge
index=$kb/index.md

if [ ! -d "$kb" ]; then
  echo "No $kb/ folder — the knowledge base is not used."
  exit 0
fi

# --- Pages and materials -------------------------------------------------------
pages=()
for f in "$kb"/*.md; do
  [ -f "$f" ] || continue
  [ "$f" = "$index" ] && continue
  pages+=("$f")
done

materials=()
if [ -d "$kb/sources" ]; then
  while IFS= read -r -d '' f; do
    [ "$f" = "$kb/sources/README.md" ] && continue
    materials+=("$f")
  done < <(find "$kb/sources" -type f ! -name '.*' -print0 | sort -z)
fi

echo "Starter Kit: knowledge base check — pages: ${#pages[@]}, materials: ${#materials[@]}"
if [ "${#pages[@]}" -eq 0 ] && [ "${#materials[@]}" -eq 0 ]; then
  echo "The knowledge base is empty — nothing to check."
  exit 0
fi

notes=0
warn() { echo "WARN  $*"; notes=$((notes + 1)); }
ok()   { echo "OK    $*"; }

# Page header: the lines between the first and second "---" line at the top of the file.
frontmatter() {
  tr -d '\r' < "$1" | awk 'NR == 1 && $0 != "---" { exit } NR == 1 { next } $0 == "---" { exit } { print }'
}
# Header field value: field "<header>" <key>
field() {
  printf '%s\n' "$1" | grep -E "^$2:" | head -n 1 | cut -d: -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}
# Paths from a value like [a.md, b.md] — one per line.
list_items() {
  printf '%s\n' "$1" | sed -e 's/^\[//' -e 's/\]$//' | tr ',' '\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e "s/^[\"']//" -e "s/[\"']\$//" | grep -v '^$'
}

# --- 1. Page headers -------------------------------------------------------------
header_notes=0
referenced=""
for p in "${pages[@]}"; do
  fm=$(frontmatter "$p")
  if [ -z "$fm" ]; then
    warn "$p: no header between --- lines (type, status, sources, date)"; header_notes=$((header_notes + 1))
    continue
  fi
  missing=""
  for key in type status sources updated; do
    value=$(field "$fm" "$key")
    [ "$key" = sources ] && value=$(list_items "$value")
    [ -n "$value" ] || missing="$missing $key"
  done
  if [ -n "$missing" ]; then
    warn "$p: header fields not filled:$missing"; header_notes=$((header_notes + 1))
  fi
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    if [ ! -e "$kb/$item" ]; then
      warn "$p: sources lists a path that does not exist: $item"; header_notes=$((header_notes + 1))
    fi
    referenced="$referenced$item
"
  done <<EOF
$(list_items "$(field "$fm" sources)")
EOF
done
[ "$header_notes" -eq 0 ] && ok "page headers are filled"

# --- 2. Catalog -----------------------------------------------------------------
if [ ! -f "$index" ]; then
  warn "no catalog $index"
else
  index_notes=0
  for p in "${pages[@]}"; do
    name=${p#"$kb"/}
    if ! grep -qF "]($name)" "$index" && ! grep -qF "](./$name)" "$index"; then
      warn "page $name is missing from $index"; index_notes=$((index_notes + 1))
    fi
  done
  [ "$index_notes" -eq 0 ] && ok "all pages are in the catalog"
fi

# --- 3. Links -------------------------------------------------------------------
link_notes=0
for f in "$index" "${pages[@]}"; do
  [ -f "$f" ] || continue
  dir=$(dirname "$f")
  while IFS= read -r target; do
    [ -n "$target" ] || continue
    case "$target" in http://*|https://*|mailto:*) continue ;; esac
    if [ ! -e "$dir/$target" ]; then
      warn "$f: broken link $target"; link_notes=$((link_notes + 1))
    fi
  done <<EOF
$(tr -d '\r' < "$f" | grep -oE '\]\([^)[:space:]]+\)' | sed -E -e 's/^\]\(//' -e 's/\)$//' -e 's/#.*$//')
EOF
done
[ "$link_notes" -eq 0 ] && ok "no broken links"

# --- 4. Materials not yet studied -----------------------------------------------
unread=0
for m in "${materials[@]}"; do
  rel=${m#"$kb"/}
  if ! printf '%s' "$referenced" | grep -qxF "$rel"; then
    warn "material not studied: $m (no page lists it in sources)"; unread=$((unread + 1))
  fi
done
[ "$unread" -eq 0 ] && ok "all materials are studied"

# --- 5. Materials changed after studying ---------------------------------------
if ! hash_file /dev/null >/dev/null 2>&1; then
  ok "no sha256sum or shasum — material changes were not checked"
else
  changed=0
  for p in "${pages[@]}"; do
    fm=$(frontmatter "$p")
    expected=$(field "$fm" source_sha256)
    [ -n "$expected" ] || continue
    first=$(list_items "$(field "$fm" sources)" | head -n 1)
    [ -n "$first" ] && [ -f "$kb/$first" ] || continue
    actual=$(hash_file "$kb/$first")
    if [ "$actual" != "$expected" ]; then
      warn "$p: material $first changed after it was studied — recheck the page and update source_sha256"; changed=$((changed + 1))
    fi
  done
  [ "$changed" -eq 0 ] && ok "materials have not changed since they were studied"
fi

# --- Result ---------------------------------------------------------------------
echo
if [ "$notes" -gt 0 ]; then
  echo "Result: findings: $notes. They do not block a commit; fix them following prompts/09-knowledge.md."
  exit 1
fi
echo "Result: no findings."
exit 0
