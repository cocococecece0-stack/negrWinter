# negrWinter — обязательные правила

## Экономия контекста (обязательно для всех исполнителей)

- Сначала ищи `grep`/`rg`, потом читай только нужный диапазон строк (offset/limit, `sed -n`).
- Большие файлы и логи целиком не читай; сначала проверь размер, структуру и релевантные места.
- Вывод команд обрезай: `head`, `tail`, фильтр по нужным строкам. Для тестов сохраняй полный лог в файл и выводи краткий итог и ошибки.
- Не перечитывай то, что уже прочитано в этой сессии, если файл не изменился.

Список handoff-документов ниже — порядок поиска контекста, а не требование загружать их целиком. Читай только разделы, необходимые текущей задаче; проверяй актуальные версии файлов и не сокращай обязательные тесты.

Читайте в порядке: [MASTER_CONTEXT](docs/handoff/MASTER_CONTEXT.md) → [DEVELOPMENT_HISTORY](docs/handoff/DEVELOPMENT_HISTORY.md) → [USER_REQUIREMENTS](docs/handoff/USER_REQUIREMENTS.md) → [CITIES_MASTER_PLAN](docs/handoff/CITIES_MASTER_PLAN.md) → [TECHNICAL_ARCHITECTURE](docs/handoff/TECHNICAL_ARCHITECTURE.md) → [CURRENT_STATE](docs/handoff/CURRENT_STATE.md) → [KNOWN_ISSUES](docs/handoff/KNOWN_ISSUES.md) → [DECISIONS](docs/handoff/DECISIONS.md) → [REJECTED_IDEAS](docs/handoff/REJECTED_IDEAS.md) → [ROADMAP](docs/handoff/ROADMAP.md) → [NEXT_TASK](docs/handoff/NEXT_TASK.md) → [ENVIRONMENT_SETUP](docs/handoff/ENVIRONMENT_SETUP.md) → [CHANGELOG](docs/handoff/CHANGELOG.md) → [UNRESOLVED_QUESTIONS](docs/handoff/UNRESOLVED_QUESTIONS.md).
Перед работой fetch актуального main, git status, сверка параллельных веток. Работать в отдельной ветке, PR и тесты перед merge. Не force push, не удалять историю, не перезаписывать чужие изменения. Продолжать существующую Godot игру, не создавать новую; не менять движок, концепцию, архитектуру без разрешения; не удалять рабочие механики, города, районы, сюжет или ресурсы; не заменять качественные ассеты примитивами, не снижать графику ради простоты. Большие переписывания только обоснованно. Не выдумывать договорённости, не выдавать генерацию за игровые кадры, не заявлять тесты без запуска или FPS без физического iPhone. Сохранять откат через Git, обновлять handoff после крупного этапа, не начинать следующий город раньше завершения текущего, существенные изменения концепции согласовать. Не требовать от владельца скачивания для обычных тестов. Не хранить секреты.