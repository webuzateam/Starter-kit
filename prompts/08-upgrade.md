# Обновление Starter Kit

Запускается командой `ОБНОВИТЬ STARTER KIT` (`UPGRADE KIT`). Цель — получить новую версию правил и сценариев, не потеряв ни одного данного проекта.

## 1. Подготовка (ничего не меняя)

1. Текущая версия — `.starter-kit/VERSION`.
2. Рабочее дерево чистое. Если нет — предложи сначала `ЗАКРЫВАЕМ СЕССИЮ`.
3. Узнай у пользователя источник новой версии: архив релиза с GitHub или команда `npx degit webuzateam/Starter-kit <временная папка>` (скачивание — с разрешения). Версия на английском — `npx degit webuzateam/Starter-kit#en`; язык текущей установки записан в `.starter-kit/LANGUAGE`. Распакуй во **временную папку вне проекта**.
4. Прочитай [CHANGELOG](https://github.com/webuzateam/Starter-kit/blob/main/CHANGELOG.md) Starter Kit или сравни файлы и покажи пользователю, что изменится.

## 2. Кому принадлежит файл

| Файлы | Принадлежат | Что делать |
|---|---|---|
| `prompts/*`, `.starter-kit/VERSION`, `.starter-kit/LANGUAGE`, `.starter-kit/preflight.sh`, `.starter-kit/check-knowledge.sh`, `.starter-kit/hooks/*`, `.claude/commands/kit-*.md`, `docs/HOW_IT_WORKS.md`, `docs/decisions/DECISION_TEMPLATE.md`, `logs/sessions/SESSION_TEMPLATE.md`, `CLAUDE.md` | Starter Kit | Заменить новой версией после показа различий |
| `AGENTS.md` | Смешанный | Взять новую версию, перенести без изменений содержимое между маркерами `PROJECT-RULES` |
| `.gitignore`, `.env.example` | Смешанный | Добавить новые строки Starter Kit, проектные строки сохранить |
| `docs/PROJECT_POLICY.md`, `docs/PROJECT_QUESTIONNAIRE.md` | Проект | Не перезаписывать. Если в новой версии появились новые правила или вопросы — показать и предложить добавить |
| `README.md`, остальные `docs/*`, `.starter-kit/config`, `logs/`, `knowledge/`, `src/`, `outputs/` и всё прочее | Проект | Никогда не перезаписывать. Если папки или файла из новой версии в проекте ещё нет (например, `knowledge/` при обновлении с версии до 1.3.0) — скопировать |

## 3. Применение

Покажи план: какие файлы заменяются, какие объединяются, какие новые правила предлагается добавить. Применяй только после явного подтверждения. Затем:

1. Обнови `.starter-kit/VERSION`.
2. Запусти аудит `prompts/02-audit-project.md`.
3. Запиши обновление в `docs/STATUS.md`; при существенных изменениях правил создай решение в `docs/decisions/`.
4. Удали временную папку с новой версией.

Commit — по команде `ЗАКРЫВАЕМ СЕССИЮ`.
