# negrWinter — Час прилива
Снимок 26.12.2026, игровой main 3d47556c05f6afadca8775eab3e6deb0a7251344. Репозиторий https://github.com/cocococecece0-stack/negrWinter. Нативный Godot, ПК Windows/Linux и iOS, iPhone 11 Pro основной мобильный ориентир. Текущий город Аурелия, не переходить к третьему. Цель — фотореалистичный интерактивный мир, не просто процедурная карта.
## Достоверность
[U] прямое требование пользователя или восстановленный фрагмент его сообщения; [C] код/репозиторий; [T] результат CI или явно исторический тест; [V] непосредственно просмотренный игровой кадр (в текущем аудите новых кадров не просмотрено); [P] предложение ИИ, не подтверждённое пользователем; [?] неизвестно. История доступна фрагментарно, не полный экспорт чатов. Старые отчёты ИИ не равны прямым требованиям. Успешный рендер не означает визуальную оценку.
## Навигация
- [DEVELOPMENT_HISTORY](DEVELOPMENT_HISTORY.md)
- [USER_REQUIREMENTS](USER_REQUIREMENTS.md)
- [CITIES_MASTER_PLAN](CITIES_MASTER_PLAN.md)
- [TECHNICAL_ARCHITECTURE](TECHNICAL_ARCHITECTURE.md)
- [CURRENT_STATE](CURRENT_STATE.md)
- [KNOWN_ISSUES](KNOWN_ISSUES.md)
- [DECISIONS](DECISIONS.md)
- [REJECTED_IDEAS](REJECTED_IDEAS.md)
- [ROADMAP](ROADMAP.md)
- [NEXT_TASK](NEXT_TASK.md)
- [ENVIRONMENT_SETUP](ENVIRONMENT_SETUP.md)
- [CHANGELOG](CHANGELOG.md)
- [UNRESOLVED_QUESTIONS](UNRESOLVED_QUESTIONS.md)
Существующие README, docs/AURELIA.md, MOROZOV_CITY.md, MOROZOV_STAGE_1.md, NATIVE_PORT_STATUS.md, GODOT_CITY_ART.md, ANIMATION_PIPELINE.md, MESH_INVENTORY.md, LOCAL_TEST_RESULTS.txt и native/MOROZOV_DEVELOPMENT.md сохраняются. При расхождении проверять актуальный код, не стирать историю.
## Стартовый промпт
Продолжай существующий cocococecece0-stack/negrWinter. Прочитай AGENTS.md и все docs/handoff в указанном порядке, затем проверь свежий main и CI. Текущий этап Аурелия. Работай в отдельной ветке, не меняй концепцию, не удаляй механики, проверяй Godot, предоставляй реальные кадры и обновляй handoff. Не утверждай неподтверждённое. Начни с NEXT_TASK.md, не переходи к третьему городу без завершения текущего.

## 26.12.2026 — переход к Синьхаю

[U] Этап 2 принят как игровой прототип. Текущий этап 3 — Синьхай. Новые записи в конце документов имеют приоритет над начальными снимками. См. NEXT_TASK и CURRENT_STATE. Визуальная оценка у Dots.


## 27.12.2026 — начало Ноктиса

[U] Владелец принял третий город Синьхай как игровой прототип и разрешил переход к Ноктису. Активен этап 4. Более ранние указания ждать приёмку третьего города заменены этим решением.


## 27.12.2026 — графика четырёх городов

[U] Ноктис принят как игровой прототип. Теперь приняты все четыре города. Текущий этап — общая графическая переработка Морозова, Аурелии, Синьхая и Ноктиса. Приоритет — качество на iPhone 11 Pro с оптимизацией. Визуальная оценка у Dots.


## 27.12.2026 — архитектура и улицы четырёх городов

[C] После графического этапа освещения и материалов в main вошёл [PR #26](https://github.com/cocococecece0-stack/negrWinter/pull/26). Игровой коммит `8a2efe82ca76e2e4ed09018c3a35c44e95d81f9a`, merge `004dec7b3fb352808db0e2df468644cca66e3701`. Обновлены здания и улицы всех четырёх принятых прототипов. Метрики и ссылки на сборки в конце [CURRENT_STATE](CURRENT_STATE.md). Приёмка графики у Dot остаётся отдельной.
