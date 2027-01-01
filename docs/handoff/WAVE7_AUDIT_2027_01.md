# Wave 7 Audit — 2027-01-01

Базовый срез аудита: `work/dot-wave7-hud-integrated` (`f32585b`).  
Ветка `main` остаётся на PR #36 (`76ea81c`, 421 файл) и в рамках этого аудита **не изменялась**.

## 1. Сводка интеграции
Все 12 веток Wave 6 и Wave 7 имеют `ahead=0` относительно `work/dot-wave7-hud-integrated` (`f32585b`):
- Wave 6 PR: `#140` (`work/wave6-main-core-stability`), `#141` (`work/wave6-world-architecture`), `#142` (`work/wave6-interiors-life-art`), `#143` (`work/wave6-character-production`), `#144` (`work/wave6-dynamic-weather-art`), а также `work/wave6-mobility-feel`.
- Wave 6 dot-ветки: `work/dot-wave6-audio-lifecycle-fix`, `work/dot-wave6-characters-acceptance`, `work/dot-wave6-clock-front-fix`, `work/dot-wave6-weather-acceptance`.
- Wave 7 dot-ветки: `work/dot-wave7-driving-telemetry`, `work/dot-wave7-context-hud`.

## 2. Отдельные ветки с исправлениями (без слияния в `main`)
Каждая правка вынесена в отдельную ветку от `work/dot-wave7-hud-integrated` (`f32585b`):
1. `fix/w7-climate-aurelia-rain` — исправление `native/environment/climate.gd` (`_apply_front`): учёт ручного режима погоды при переходе для Аурелии (`zone == 1`) и Ноктиса (`zone == 3`), защита от `entry` без ключа `mode`. Устраняет причину падения `native/tests/test_aurelia.gd:153`.
2. `fix/w7-hud-telemetry-polish` — защиты от `null` в `native/mobile/driving_hud.gd` (`telemetry`), поддержка передач `> 0`, проверка `spec.get("electric")`, переиспользование `speed_kmh`; кэширование `marker_title()` в `native/mobile/field.gd`.
3. `fix/w7-ci-and-docs` — расширение `paths:` и целевых веток PR в `.github/workflows/morozov-tests.yml`, добавление `test_climate`, `test_fronts`, `test_front_rewind` в прогон smoke-тестов и данный документ.
4. `chore/w7-assets-cleanup` — удаление двух неочищенных по лицензии исходных MP3 (`assets/sauna-loop.mp3`, `assets/second-sky.mp3` и их `.import`), а также аудит дубликатов и крупных ресурсов.

> Внимание: локальный Godot 4.7.2 в облачной среде аудита отсутствует. Обязательна проверка каждой ветки через GitHub Actions перед слиянием.

## 3. Открытые риски и следующий этап
- **Консолидация веток/PR:** на GitHub 299 веток и 108 открытых PR с разными базами. После зелёного CI нужно согласовать единую целевую ветку (или обновление `main`) и закрыть уже влитые PR.
- **Флак времени в `test_morozov_atlas.gd:46`:** при смене суток/фронтов во время возврата из Атласа `day` или `weather` могут разойтись с исходным снимком — стоит зафиксировать/изолировать тик в тесте.
- **Ручное освещение Аурелии:** `climate.gd:110, 130-131` и `time_director.gd:81-82` принудительно выставляют `night`/`daytime` по часам даже после вызова `chapter.lighting(...)`. Стоит явно решить контракт между авто-сутками и ручным `F6`.
- **`project.godot` на iOS:** одновременно заданы `run/max_fps.ios=30`, `window/ios/allow_high_refresh_rate=true` и `textures/default_filters/texture_mipmap_bias=-0.15` — проверить на физическом iPhone 11 Pro (рябь/мерцание PBR и стабильность 30 FPS).
- **Аппаратный профиль iPhone 11 Pro (A13):** измерить время кадра, пик VRAM, нагрев, холодную загрузку и выброс p95 в кафе/Ноктисе (на программном `llvmpipe` он не репрезентативен).
- **Очистка `.github/workflows/`:** 21 workflow-файл, часть завязана на старые ветки (`work/four-city-integrated-qa-v1`).
