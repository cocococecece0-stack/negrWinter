# Asset & Repository Size Audit — 2027-01-01

Базовый срез: `work/dot-wave7-hud-integrated` (`f32585b`, несжатое дерево **682.6 MiB**, **3 895 файлов**).

## 1. Выполнено в этой ветке
Удалены два исходных аудиофайла без очистки прав (помечены как `excluded` в `tools/release/audit.py:62` и `tools/build_audit/pck_size_report.py:13`, не используются в `native/`):
- `assets/sauna-loop.mp3` + `.import` (~153 КБ)
- `assets/second-sky.mp3` + `.import` (~1.54 МБ)

## 2. Распределение объёма по типам
| Расширение | Файлов | Объём |
|---|---:|---:|
| `.glb` | 506 | 263.4 MiB |
| `.jpg` | 360 | 213.3 MiB |
| `.png` | 101 | 99.6 MiB |
| `.webp` | 2 | 27.6 MiB |
| `.res` | 23 | 27.1 MiB |
| `.svg` | 21 | 15.0 MiB |
| `.obj` | 50 | 8.7 MiB |
| `.hdr` | 1 | 5.5 MiB |
| `.gd` | 923 | 4.8 MiB |
| `.tres` | 14 | 3.3 MiB |
| `.csv` | 13 | 3.3 MiB |

## 3. Точные дубликаты (>100 КБ, не удалялись без прогона Godot UID/import)
- `assets/country/forest_ground_04_nor_gl.jpg` == `assets/environment/forest_ground_normal.jpg` (1 296 КБ)
- `assets/country/forest_ground_04_Diffuse.jpg` == `assets/environment/forest_ground.jpg` (1 088 КБ)

Итого: **2.33 MiB** точных дубликатов. В коде (`native/city.gd`, `native/woodlands.gd`, `native/xinhai_surfaces/visit.gd`) используется `assets/environment/forest_ground*` — перед удалением `assets/country/forest_ground_04_*` нужно проверить ссылки в `.tres`/`.glb`/скриптах и переимпортировать проект в Godot.

## 4. Крупнейшие файлы и кандидаты на оптимизацию
- `assets/xinhai_facades/colour_pc.webp` — 22.8 MB
- `assets/xinhai_facades/surface_pc.jpg` — 18.3 MB
- `assets/morozov_v3/road.png` — 11.0 MB
- `native/country/basin.res` — 9.3 MB
- `assets/ground/ground_xyar.png` — 7.5 MB, `assets/ground/ground_ch.png` — 7.0 MB
- `assets/morozov/facades/masonry_nor_gl.svg` — 3.0 MB (SVG-карта нормалей — лучше запечь в растровую текстуру с mipmaps/VRAM-сжатием)
- `docs/handoff/wave4/world/PARCELS.csv` — 3.3 MB CSV в истории git
- Параллельные поколения GLB транспорта (`assets/vehicles/hero_v4/*`, `assets/transport/road/*`, `assets/transport/road/v3/*`, `assets/transport/pacific/*` по 2.8–3.4 MB каждый) — провести ревизию реально загружаемых моделей и вычистить неиспользуемые.
