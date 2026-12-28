# Северная 12

[Asphalt 02](https://polyhaven.com/a/asphalt_02) by Rob Tuytel, [CC0 1.0](https://polyhaven.com/license).
The 3 × 3 m aggregate uses the existing diffuse and OpenGL normal in the parent
directory. The missing linear [ORM](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/asphalt_02/asphalt_02_arm_1k.jpg)
is the 1024² original, verified against Poly Haven MD5 33820445f43af5e5ee484674b6939271.
Asphalt and meltwater are dielectrics. The 30 m Aerial Asphalt 01 plate and
the four [pressure moulds](../ground/SOURCES.md) stay shared with the road network.

## Реестр

В [catalog.gd](catalog.gd) указаны пути для загрузки, номера ячеек и метры.
Порядок карт — sRGB diffuse, линейная NormalGL (+Y), линейная ORM (AO,
roughness, metallic). У диэлектриков B равен нулю. Для мобильного и настольного
рендереров исходные текстуры общие, формат GPU выбирается при импорте.
Квадратные тайлы. Лицензии [Poly Haven CC0](https://polyhaven.com/license)
и [ambientCG CC0](https://docs.ambientcg.com/license/).

| Назначение | Оригинал | Сторона, м | Размещение |
|---|---|---:|---|
| Сухой асфальт | [Asphalt 02](https://polyhaven.com/a/asphalt_02) | 3 | общий 1K + ORM здесь |
| Мокрая колея | [Asphalt Snow](https://polyhaven.com/a/asphalt_snow) | 2 | ground 1536, исходники north 1K |
| Свежий снег | [Snow 01](https://polyhaven.com/a/snow_01) | 2 | streets 1K |
| Утоптанная наледь | [Snow006](https://ambientcg.com/a/Snow006) | 2.5 | 1K, здесь |
| Железобетон | [Preconcrete Wall 001](https://polyhaven.com/a/preconcrete_wall_001) | 4 | masonry 0 |
| Красный кирпич | [Brick Wall 006](https://polyhaven.com/a/brick_wall_006) | 3 | masonry 1 |
| Сколы штукатурки | [Damaged Plaster](https://polyhaven.com/a/damaged_plaster) | 1.85 | masonry 2 |
| Бетонная плита | [Concrete Slab Wall 02](https://polyhaven.com/a/concrete_slab_wall_02) | 2.1023 | masonry 3 |
| Облицовка | [Rectangular Facade Tiles 02](https://polyhaven.com/a/rectangular_facade_tiles_02) | 2.105 | cladding 0 |
| Крашеная сталь | [Box Profile Metal Sheet](https://polyhaven.com/a/box_profile_metal_sheet) | 2 | cladding 1 |
| Коррозия | [Rusty Metal Sheet](https://polyhaven.com/a/rusty_metal_sheet) | 2 | joinery 1 |
| Выветренная доска | [Wood Peeling Paint Weathered](https://polyhaven.com/a/wood_peeling_paint_weathered) | 0.762 | joinery 2 |
| Стекло с переплётом | [Modular Factory Facade](https://polyhaven.com/a/modular_factory_facade) | 1.6 | joinery 3, maps windows |
| Дерево в помещении | [Dark Wood](https://polyhaven.com/a/dark_wood) | 2 | streets 1K |
| Камень в помещении | [Marble 01](https://polyhaven.com/a/marble_01) | 1.5 | streets 1K |

Режим воды определяется высотой и давлением поверх двух сканов асфальта.
Наледь — замёрзший снег с мокрой коркой. У Snow006 метод PBRPhotogrammetry,
размер 250 см по API ambientCG. [Перепаковка](../../tools/severnaya/ice.sh)
проверяет SHA-256 архива. Размер стекла задан по высоте проектного проёма.
Это карты окон из CC0-модели, у которой нет заявленного размера тайла.
Источники и хеши [фасадных листов](../morozov/facades/SOURCES.json)
(2048² цвет и NormalGL, 1024² ORM), [земли](../../tools/morozov_ground/sources.json)
и [интерьеров](../streets/SOURCES.json). Библиотека использует уже импортированные
ресурсы по ссылкам. У земли ORM-каналы диэлектриков уплотнены в XYAR.

Файлы [fixtures.json](fixtures.json) дополняют существующие UV моделей.
Карты веток Fir Sapling Medium, коры Tree Small 02 и Metal Trash Can — из
тех же комплектов Poly Haven CC0, что уже используемые цвета. Применяются
на елях у Северной и у остановки М10. Геометрия, UV2 и карты контактной
окклюзии [входной группы](../../tools/severnaya/portal.py) — авторские.
