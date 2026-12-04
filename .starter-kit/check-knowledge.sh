#!/usr/bin/env bash
# Starter Kit: механическая проверка базы знаний knowledge/ — без AI и без сети.
#
# Использование:
#   bash .starter-kit/check-knowledge.sh                проверить базу знаний
#   bash .starter-kit/check-knowledge.sh --hash <файл>   вывести sha256 файла для поля source_sha256
#
# Коды выхода: 0 — замечаний нет; 1 — есть замечания (commit они не блокируют); 2 — ошибка запуска.
# Совместим с bash 3.2 (macOS), Linux и Git Bash (Windows).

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
    [ -f "$2" ] || { echo "Файл не найден: $2" >&2; exit 2; }
    hash_file "$2" || { echo "Нет команды sha256sum или shasum" >&2; exit 2; }
    exit 0 ;;
  -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
  *) echo "Неизвестный параметр: $1 (см. --help)" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd) || exit 2
cd "$root" || exit 2

kb=knowledge
index=$kb/index.md

if [ ! -d "$kb" ]; then
  echo "Папки $kb/ нет — база знаний не используется."
  exit 0
fi

# --- Страницы и материалы -------------------------------------------------------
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

echo "Starter Kit: проверка базы знаний — страниц ${#pages[@]}, материалов ${#materials[@]}"
if [ "${#pages[@]}" -eq 0 ] && [ "${#materials[@]}" -eq 0 ]; then
  echo "База знаний пуста — проверять нечего."
  exit 0
fi

notes=0
warn() { echo "WARN  $*"; notes=$((notes + 1)); }
ok()   { echo "OK    $*"; }

# Шапка страницы: строки между первой и второй строкой «---» в начале файла.
frontmatter() {
  tr -d '\r' < "$1" | awk 'NR == 1 && $0 != "---" { exit } NR == 1 { next } $0 == "---" { exit } { print }'
}
# Значение поля шапки: field "<шапка>" <ключ>
field() {
  printf '%s\n' "$1" | grep -E "^$2:" | head -n 1 | cut -d: -f2- | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}
# Список путей из значения вида [a.md, b.md] — по одному в строке.
list_items() {
  printf '%s\n' "$1" | sed -e 's/^\[//' -e 's/\]$//' | tr ',' '\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e "s/^[\"']//" -e "s/[\"']\$//" | grep -v '^$'
}

# --- 1. Шапки страниц -------------------------------------------------------------
header_notes=0
referenced=""
for p in "${pages[@]}"; do
  fm=$(frontmatter "$p")
  if [ -z "$fm" ]; then
    warn "$p: нет шапки между строками --- (тип, статус, источники, дата)"; header_notes=$((header_notes + 1))
    continue
  fi
  missing=""
  for key in type status sources updated; do
    value=$(field "$fm" "$key")
    [ "$key" = sources ] && value=$(list_items "$value")
    [ -n "$value" ] || missing="$missing $key"
  done
  if [ -n "$missing" ]; then
    warn "$p: в шапке не заполнено:$missing"; header_notes=$((header_notes + 1))
  fi
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    if [ ! -e "$kb/$item" ]; then
      warn "$p: в sources указан несуществующий путь $item"; header_notes=$((header_notes + 1))
    fi
    referenced="$referenced$item
"
  done <<EOF
$(list_items "$(field "$fm" sources)")
EOF
done
[ "$header_notes" -eq 0 ] && ok "шапки страниц заполнены"

# --- 2. Каталог -----------------------------------------------------------------
if [ ! -f "$index" ]; then
  warn "нет каталога $index"
else
  index_notes=0
  for p in "${pages[@]}"; do
    name=${p#"$kb"/}
    if ! grep -qF "]($name)" "$index" && ! grep -qF "](./$name)" "$index"; then
      warn "страницы $name нет в $index"; index_notes=$((index_notes + 1))
    fi
  done
  [ "$index_notes" -eq 0 ] && ok "все страницы есть в каталоге"
fi

# --- 3. Ссылки ------------------------------------------------------------------
link_notes=0
for f in "$index" "${pages[@]}"; do
  [ -f "$f" ] || continue
  dir=$(dirname "$f")
  while IFS= read -r target; do
    [ -n "$target" ] || continue
    case "$target" in http://*|https://*|mailto:*) continue ;; esac
    if [ ! -e "$dir/$target" ]; then
      warn "$f: битая ссылка $target"; link_notes=$((link_notes + 1))
    fi
  done <<EOF
$(tr -d '\r' < "$f" | grep -oE '\]\([^)[:space:]]+\)' | sed -E -e 's/^\]\(//' -e 's/\)$//' -e 's/#.*$//')
EOF
done
[ "$link_notes" -eq 0 ] && ok "битых ссылок нет"

# --- 4. Неизученные материалы ---------------------------------------------------
unread=0
for m in "${materials[@]}"; do
  rel=${m#"$kb"/}
  if ! printf '%s' "$referenced" | grep -qxF "$rel"; then
    warn "материал не изучен: $m (на него не ссылается ни одна страница в поле sources)"; unread=$((unread + 1))
  fi
done
[ "$unread" -eq 0 ] && ok "все материалы изучены"

# --- 5. Материалы, изменившиеся после изучения ----------------------------------
if ! hash_file /dev/null >/dev/null 2>&1; then
  ok "нет sha256sum или shasum — изменения материалов не проверялись"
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
      warn "$p: материал $first изменился после изучения — перепроверьте страницу и обновите source_sha256"; changed=$((changed + 1))
    fi
  done
  [ "$changed" -eq 0 ] && ok "материалы не менялись после изучения"
fi

# --- Итог -----------------------------------------------------------------------
echo
if [ "$notes" -gt 0 ]; then
  echo "Итог: замечаний — $notes. Commit они не блокируют; исправьте по prompts/09-knowledge.md."
  exit 1
fi
echo "Итог: замечаний нет."
exit 0
