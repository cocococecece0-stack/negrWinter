# Обитаемые интерьеры четырёх городов · V3

[Draft PR #95](https://github.com/cocococecece0-stack/negrWinter/pull/95) · `work/four-city-authentic-interiors-v3` → `work/four-city-world-quality-v2`. База PR92 `d41a5850714825d03b82502f1ef1884379f2a01f`. Код и тесты `70ce382b8b1b2809dfc63606a33941af56150b9e`. Последний коммит добавляет этот документ и таблицу адресов.

[Карта и координаты для Сони](AUTHENTIC_INTERIORS_CAMERAS.csv) · [Источники, авторы, версии и SHA-256](../../assets/authentic/sources.json) · [Расстановка в метрах](../../native/interior_world/arrangement.gd) · [Привязки к генератору](../../native/interior_world/layout.gd)

## Как считать охват

На основном маршруте 17 визитов. Это 16 постоянных комнат плюс галерея `aurelia_exhibit_8200_200`. Она же входит в полный обход 137 галерей. Всего **153 разных адреса** с дополнительной подвижной мебелью. Уличные прилавки, Верфь, почта и верхние залы считаются отдельно. Из 13 проверенных мест основного маршрута 12 постоянных и одно в галерее. С учётом полного обхода имеется 149 исходных мест и 7 новых. Другие кресла, кушетки и табуреты служат обстановкой.

| Город | Адреса и назначение | Изменения в игре |
|---|---|---|
| Морозов | flat01, flat02, shop, workshop, тамбур, 5 площадок | В первой квартире заменён старый диван в его габарите, добавлены кресло и книги. Во второй рядом со швейным столом появились буфет, чайник, эмалированная посуда и кресло. Две внутренние оконные ниши с ребром 25 см, стеклом и разной сборкой штор, рейки с крючками. В магазине выпечка на весах, доске и полках, сохранена касса. В ремонтной тележка с тисками, ящик, лампа. У почты добавлены таблички, конверты и накладки на поручни. |
| Аурелия | 4 зала, 137 галерей | Зона ожидания с диваном и креслом, кофейная тележка и посадка, кашпо и контейнеры, выставочные тумбы с рамкой, часами и вазами. Стойки и сюжетные пульты остаются штатными. В галереях обжит противоположный торец, свободна ось входа и макета. |
| Синьхай | 4 порта, TeaCourt, 2 рабочих стола Верфи | Инструментальная тумба и рабочий свет, две группы керамики, приборы и витрины, ящики и тара. Чайный стол, табуреты, резное кресло и консоль, настоящий сервиз в существующем действии подъёма. На столах Верфи добавлены прибор и ведро, сохранены тиски, ящики и дрель. |
| Ноктис | 3 нижние мастерские, 18 прилавков, Архив, Обсерватория и Венец | Кованый фонарь, масляная лампа, высокий и настольные часы, книжные секции с переплётами, корзины. По 6 вывесок на площадь, три группы товаров с разными раскладками. В верхних залах фиксированные книжные полки, столы с часами и фонари у парапета. Подвижные стеллажи Архива, небесный механизм и печатный пресс сохранены. |

### Галереи

Деление генератора по четырём регионам даёт 48 / 32 / 36 / 21 адрес, из них 10 на границе. Арендатора по-прежнему определяет PR92. Для расстановки используются стабильный ключ галереи и район. Вариант 0 оставляет боковой подход с подвесом, 1 разворачивает группу по другой стороне и меняет свет на тёплый, 2 ставит вторую зелёную группу вместо подвеса и даёт более нейтральный свет. У Vault в варианте 1 круглый журнальный стол. Повторный вход не меняет комплект.

| Профиль | v0 | v1 | v2 | Всего |
|---|---:|---:|---:|---:|
| Vault | 10 | 14 | 17 | 41 |
| Salon | 12 | 10 | 17 | 39 |
| Roastery | 10 | 12 | 10 | 32 |
| Orangery | 8 | 9 | 8 | 25 |

## Состояние, физика и выгрузка

* Один активный адрес. При смене освобождаются узлы, меши и подписки. В комнате остаются один атласный пакет неподвижных предметов, один анимированный фасад с коллизией и максимум один дополнительный локальный источник без теней. Для книг используется MultiMesh. Сервиз заменяет старый предмет в том же узле. Ближний LOD возвращается на 9 м, дальний включается за 11 м, учитывается и второй торец зала. Дистанция до лампы не увеличивает дальность действия.
* Вход и двери читает прежний реестр. Дальность рукоятки до 2,35 м. Луч проверяет заслоняющие коллизии. Ящик движется на 25 см, картотека на 18,7 см, створка поворачивается на 1,23 рад. Ход занимает 0,54 с. Перед контактом с капсулой движение останавливается, после освобождения продолжается. Повторное действие меняет направление. Состояние задаётся целью, промежуточная доля хода в файл не записывается.
* Новая запись `interior_v1/<адрес>/storage` создаётся только при использовании. Без неё секция закрыта. Формат сохранения и прежние drawer, lamp, study, case, почтовые и сюжетные ключи сохранены. Локальный и секторный Откат идут через WorldState. Посадка временная. Путь до подушки проверяется капсулой. Сохраняется штатный возврат к виду от глаз у стены, когда камере за плечом не хватает места.
* Новые места находятся в Study, Scullery, Vault, Roastery, TeaCourt, Wick и Folio. Локальный свет квартир подчинён выключателю и рубильнику. Глобальный климат, освещение, HLOD, агентная система и транспорт не изменялись. Дополнительных динамических тел и регистрации всех товаров в PropResponse нет.

## Пайплайн и стоимость обстановки

Godot 4.7.2 stable ed1daf0bf, Blender 5.3.1 из PR46. Выполнены doctor, smoke, bpy, внутренний контроль моделей Cycles и export. PR48 установлен в локальный каталог навыков. Игра загружает 4 пары GLB по городам. У PC и Mobile одинаковый ближний меш новой мебели. Профили PR92 для PC сохранены. Полный пакет занимает около 22 МиБ в репозитории, из них около 9 МиБ GLB.

64 модели [Poly Haven](https://polyhaven.com/models), [CC0 1.0](https://polyhaven.com/license), 26 имён в метаданных авторов, 365 исходных файлов с URL и SHA-256. Исходные glTF и карты 1K адаптированы в Blender. Сварка швов, лимиты упрощения по силуэту, острые рёбра 40°, weighted normals, исходные фаски и UV. Новая сплошная фаска ко всем сканам не применялась. UV0 перенесён в атлас с защитными полями. В UV2.x записана вершинная окклюзия по пяти лучам BVH до финального упрощения. Это канал AO, он непригоден как развёртка LightmapGI.

В каждом городе одна тройка 1536², по 384² на модель до полей и деления на материалы. Цвет sRGB, NormalGL +Y и ORM как данные, R AO, G roughness, B metallic. Для исходных roughness без AO и металла используются R=1 и B=0, отдельные отсутствующие карты имеют нейтральные значения. Mipmaps, анизотропия, ASTC и BPTC в импорте. Вдали отключается чтение нормали. Геометрия и материалы ранее существующих окружений и переплётов PR92 используются со своими исходными лицензиями.

Повторная сборка использует каталог STOCK с подкаталогом на каждый ключ из [selection.txt](../../tools/authentic/selection.txt). Внутри нужны файлы из поля files реестра с теми же относительными путями. G и B — абсолютные пути рабочего дерева игры и PR46. OUT — отдельный временный каталог.

```bash
python3 "$G/tools/authentic/atlas.py" "$STOCK"
cd "$B"
for area in 0 1 2 3; do
  bash tools/blender/cloud.sh run "$G/tools/authentic/fit.py" -- "$STOCK" "$OUT" "$area"
  for tier in mobile mobile_far; do
    file="${area}_${tier}"
    bash tools/blender/cloud.sh export "$OUT/$file.blend" "$OUT/$file.glb" --profile "$tier" --ratio 1
  done
done
```

В таблице указаны размеры прежнего ближнего рабочего модуля в метрах по XYZ и дополнительные треугольники активного интерьера. Учтены секция, новый сервиз и переплёты, исключены исходный модуль, архитектура, надписи, исходная мебель и её интерактив. Числа для постоянных комнат получены после реального импорта. Диапазон для 12 планировок галерей 8 027–16 142 / 2 321–5 284. Целиком 16 моделей города в комнате не отрисовываются.

| Профиль | Модуль PR92 | Near | Far | ID моделей из каталога ниже |
|---|---|---:|---:|---|
| Study | 2.98 × 2.12 × 0.80 | 12819 | 3310 | 2, 4, 15, 0, 1, 3 |
| Scullery | 2.98 × 2.76 × 0.81 | 7778 | 2489 | 15, 2, 6, 5, 0, 3 |
| Bakehouse | 2.98 × 2.16 × 0.80 | 7788 | 2491 | 2, 8, 15, 7, 9, 10, 3 |
| Repair | 2.98 × 2.72 × 0.80 | 9120 | 2571 | 2, 11, 15, 13, 12, 14 |
| Vault | 2.98 × 2.21 × 0.80 | 10586 | 3112 | 19, 31, 17, 16, 28, 30, 27 |
| Roastery | 2.98 × 2.80 × 0.81 | 9920 | 2899 | 19, 29, 23, 21, 22, 27 |
| Orangery | 2.98 × 2.10 × 0.81 | 15843 | 5189 | 19, 25, 24, 26, 27 |
| Salon | 2.97 × 2.36 × 0.80 | 9646 | 2818 | 19, 30, 28, 29, 31, 27 |
| Foundry | 2.98 × 2.12 × 0.80 | 7246 | 2757 | 33, 42, 43, 44, 45 |
| Porcelain | 3.07 × 2.32 × 0.80 | 14772 | 6146 | 33, 34, 41, 38, 39, 40, 37 |
| Meridian | 3.06 × 2.32 × 0.80 | 11812 | 5282 | 33, 34, 39, 46, 40 |
| Cordage | 2.98 × 2.11 × 0.80 | 9376 | 3417 | 33, 45, 47, 42 |
| Wick | 3.07 × 2.40 × 0.80 | 10066 | 3623 | 48, 63, 62, 51, 55, 50 |
| Escapement | 2.98 × 2.34 × 0.80 | 13381 | 4109 | 48, 54, 53, 58 |
| Folio | 2.98 × 2.17 × 0.80 | 12424 | 6361 | 48, 49, 50, 57, 55 |
| TeaCourt | 3.07 × 2.32 × 0.80 | 17874 | 6580 | 33, 36, 37, 35, 32, 34, 39, 41 |

## Техническая приёмка

Производственная сцена `native/morozov_destructible_demo.tscn`, игровые движение и ввод. Начало каждого маршрута задаётся у точки входа. Проверка не является непрерывным пешим переходом между всеми адресами. Графические счётчики снимались без чтения пикселей.

| Тест | Результат |
|---|---|
| tools/interior_world/routes.gd | Исходная серия 954/954, 17 визитов, 94 действия, 13 посадок, 18 прилавков и оба стола Верфи |
| tools/authentic/routes.gd | 1145/1145 с профилями Mobile и PC, в том числе 17 дополнительных открытий и 17 локальных возвратов вне исходного счётчика 94. Для длинного обхода Морозова включён штатный режим метели. |
| tools/authentic/gallery.gd | 137/137, 6853/6853 проверок, 548 исходных действий, 137 посадок, дополнительно 137 открытий и 137 Откатов. Прогон сделан до последнего уточнения LOD второго торца. |
| tools/authentic/visits.gd | 86/86 при 30 Гц и 86/86 при 60 Гц, по 7 новых посадок, обе камеры и выход, три верхних зала, выгрузка |
| tools/authentic/state.gd и legacy.gd | Ход 17/33 физических шага при 30/60 Гц, блокировка, смена направления, 3 повторных входа, запись и загрузка в новой сцене, оба Отката, контрольная точка. Отдельный файл создан чистой PR92 с --write-v2 и загружен V3 с четырьмя прежними действиями. |
| tools/authentic/import_check.gd, budget.gd, tools/world_quality/check.gd | 64 пары моделей, 5 пар отделяемых деталей, UV0/UV2, касательные, размеры, 16 старых профилей и 32 поверхности. Forward+ Vulkan 320×180, 48 конфигураций, включая 12 планировок. Пересечений новых габаритных коллизий между собой с допуском 17,5 мм не обнаружено. В живой сцене отдельно проверены пересечения со штатными телами. |
| tools/horizon/clearance.gd | Vulkan Mobile, оба LOD, 16 деревьев, 169 984 вершины, 0 пересечений, минимум 0,680 м. |
| tools/four_city_qa/retention.gd | 4 круга, 400 сменившихся участков освобождены, 0 orphan nodes после закрытия. |
| native/tests | Пройдены test_morozov_presentation, test_morozov_thresholds, test_expedition_stairs, test_expedition_gestures, test_world_state, test_four_city_transfers, test_xinhai_ports, test_noctis_market_walk и test_xinhai_line. На первом проходе к подстанции табурет блокировал путь. После переноса мебели пройдены подстанции, Звонница, мосты, печатная, сохранения и возврат. |

Запуск с отдельным XDG_DATA_HOME на каждый тест. Для маршрутов `godot --headless --fixed-fps 60 --script tools/authentic/routes.gd -- --touch`. Для 30 Гц в visits и state указать одновременно `--fixed-fps 30` и `-- --touch --30`. Для legacy требуется один и тот же временный каталог и новое имя INTERIOR_TEST_SLOT с префиксом qa_v2_ в двух рабочих деревьях. Бюджет Forward+ проверен с устройством Vulkan, без headless.

## Одинаковые точки PR92 → V3

[paired.gd](../../tools/authentic/paired.gd), отдельный процесс для каждого ROOM_CITY 0, 8, 9, 10. Скрипт применён к исходному коду PR92 и к рабочему дереву V3. Mobile Vulkan llvmpipe, 480×270, scale 1, FOV 72°, фиксированный шаг 60, без VSync. Пять кадров прогрева, медианы следующих семи. Последний столбец — максимум из семи. Память показывает всю сцену по счётчику рендерера. Замеры выполнялись во время разработки, до финальных уточнений в других комнатах и документации. Нагрузка хоста от параллельных проверок менялась. Особенно заметен рост времени даже на улице при одинаковой геометрии. Эти времена нельзя переносить на A13 или считать изолированной стоимостью мебели.

| Точка | Draw calls | Примитивы | VRAM, МиБ | Медиана, мс | Максимум, мс |
|---|---:|---:|---:|---:|---:|
| Морозов снаружи | 85 → 84 | 141555 → 142315 | 501.7 → 501.8 | 895.5 → 804.0 | 1050.6 → 1047.3 |
| Study | 106 → 108 | 177168 → 190321 | 529.2 → 539.1 | 770.5 → 1073.4 | 880.9 → 1093.1 |
| Аурелия снаружи | 78 → 78 | 105505 → 105505 | 494.8 → 494.9 | 543.3 → 823.0 | 1227.3 → 1919.9 |
| Vault | 41 → 43 | 72392 → 82834 | 508.9 → 518.6 | 443.2 → 687.4 | 1028.2 → 1095.2 |
| Синьхай снаружи | 50 → 50 | 51927 → 51927 | 539.0 → 539.1 | 251.2 → 792.5 | 318.6 → 863.6 |
| Foundry | 12 → 14 | 15671 → 22591 | 553.1 → 562.7 | 243.3 → 835.2 | 287.1 → 1001.8 |
| Ноктис снаружи | 42 → 42 | 44593 → 44593 | 469.0 → 469.1 | 451.1 → 600.2 | 1065.7 → 765.9 |
| Wick | 45 → 47 | 66069 → 76135 | 483.0 → 492.8 | 230.1 → 326.1 | 352.5 → 486.0 |

## Координаты для Сони

[CSV, 344 записи](AUTHENTIC_INTERIORS_CAMERAS.csv). Числа — мировые XYZ в метрах с точкой, Y вверх. wide_eye и near_eye задают позицию глаза, target — куда смотреть. Для игрока на ногах центр капсулы примерно на 0,65 м ниже глаза. Сначала открыть дверь или войти на площадку обычным маршрутом, чтобы активировать адрес. В галереях искать по точному save_key. Для сюжетных залов действуют обычные условия доступа.

* storage — 153 позиции рукояток. Для съёмки исходного рабочего места в той же строке есть bench_eye, drawer, lamp, study, case и seat_target для свободного места. После открытия целиться в движущуюся ручку. USE открывает или закрывает, REWIND возвращает последнее изменение.
* ensemble — 153 дополнительных ракурса на жилую или рабочую группу и дальний торец каждой галереи. guest — 7 точек посадки. study — 20 точек подъёма товара или инструмента. mail — 6 почтовых створок. display — 3 верхних зала. lining — окна двух квартир.
* Ориентиры получены из поз генератора, введённых камер и испытаний. Общие планы рассчитаны по планировке. Композиция и видимость за стеклом вручную в игре не оценивались. Игровых скриншотов и видео не создавалось.

## Границы результата

В работе сохранены исходные корпуса, кровати, рабочие модули PR92 и существенная часть декора. У квартир появились внутренние проёмы при сохранённом наружном одностороннем слое, ширина проходов не менялась. Отдельных моделей обуви, новой мойки, полноценного нового кухонного гарнитура и дополнительного механизма свободного вращения пальцами нет. Предметы используют прежний управляемый подъём с поворотом и возвратом. У шкафов подвижна выбранная секция, остальные остаются статическими. Отдельный PC-набор 4K и запечённые световые карты не создавались. Фактическое движение каждого мелкого товара, зазоры всех декоративных поверхностей, тепловой режим и FPS на физическом iPhone не проверялись. Известная проверка test_xinhai_facades из PR92 не запускалась, глобальная погода не затронута.

## Каталог Poly Haven

Сумма ближних и дальних треугольников включает отделённые детали. Бюджет малых предметов ориентировочный. Плетение корзины 56 сохранило 2470 / 1762 треугольника после упрощения. Суммы наборов Морозов 22100 / 7012, Аурелия 26334 / 8187, Синьхай 22404 / 8001, Ноктис 25725 / 9445.

| ID | Модель и источник | Автор по Poly Haven | Near | Far |
|---:|---|---|---:|---:|
| 0 | [ArmChair_01](https://polyhaven.com/a/ArmChair_01) | Kirill Sannikov | 2299 | 713 |
| 1 | [painted_wooden_sofa](https://polyhaven.com/a/painted_wooden_sofa) | Kirill Sannikov | 2300 | 712 |
| 2 | [painted_wooden_cabinet](https://polyhaven.com/a/painted_wooden_cabinet) | Kirill Sannikov | 1657 | 571 |
| 3 | [painted_wooden_shelves](https://polyhaven.com/a/painted_wooden_shelves) | Kirill Sannikov | 524 | 192 |
| 4 | [book_encyclopedia_set_01](https://polyhaven.com/a/book_encyclopedia_set_01) | John Malcolm | 2400 | 744 |
| 5 | [pot_enamel_01](https://polyhaven.com/a/pot_enamel_01) | Kuutti Siitonen | 960 | 296 |
| 6 | [vintage_electric_kettle](https://polyhaven.com/a/vintage_electric_kettle) | SV Garip | 1099 | 339 |
| 7 | [wooden_cutting_board](https://polyhaven.com/a/wooden_cutting_board) | Kuutti Siitonen | 458 | 142 |
| 8 | [carrot_cake](https://polyhaven.com/a/carrot_cake) | Greg Zaal, James Ray Cock | 970 | 300 |
| 9 | [croissant](https://polyhaven.com/a/croissant) | Greg Zaal, Dario Barresi | 850 | 262 |
| 10 | [hamburger_buns](https://polyhaven.com/a/hamburger_buns) | Alexander Shulha | 1120 | 346 |
| 11 | [metal_toolbox](https://polyhaven.com/a/metal_toolbox) | Mateusz Sadek | 1350 | 416 |
| 12 | [bench_vice_01](https://polyhaven.com/a/bench_vice_01) | Yann Kervran, Antanas Kep | 1279 | 395 |
| 13 | [tool_cart](https://polyhaven.com/a/tool_cart) | Savva Zakharov | 2249 | 821 |
| 14 | [desk_lamp_arm_01](https://polyhaven.com/a/desk_lamp_arm_01) | Yann Kervran, Kuutti Siitonen | 1346 | 385 |
| 15 | [vintage_telephone_wall_clock](https://polyhaven.com/a/vintage_telephone_wall_clock) | Adrian C | 1239 | 378 |
| 16 | [modern_arm_chair_01](https://polyhaven.com/a/modern_arm_chair_01) | Vibrant Nordic | 2350 | 728 |
| 17 | [sofa_02](https://polyhaven.com/a/sofa_02) | Kirill Sannikov | 2200 | 681 |
| 18 | [modern_coffee_table_01](https://polyhaven.com/a/modern_coffee_table_01) | Amin | 940 | 290 |
| 19 | [modern_wooden_cabinet](https://polyhaven.com/a/modern_wooden_cabinet) | Patrik Pangerl | 1947 | 442 |
| 20 | [coffee_table_round_01](https://polyhaven.com/a/coffee_table_round_01) | Ulan Cabanilla | 899 | 274 |
| 21 | [bar_chair_round_01](https://polyhaven.com/a/bar_chair_round_01) | Dairon Sanchez | 885 | 271 |
| 22 | [dining_chair_02](https://polyhaven.com/a/dining_chair_02) | James Ray Cock | 1399 | 434 |
| 23 | [CoffeeCart_01](https://polyhaven.com/a/CoffeeCart_01) | Joe Seabuhr | 3799 | 1170 |
| 24 | [potted_plant_01](https://polyhaven.com/a/potted_plant_01) | Rico Cilliers | 3690 | 1209 |
| 25 | [potted_plant_02](https://polyhaven.com/a/potted_plant_02) | Rico Cilliers | 2070 | 806 |
| 26 | [planter_box_01](https://polyhaven.com/a/planter_box_01) | James Ray Cock | 1276 | 378 |
| 27 | [modern_ceiling_lamp_01](https://polyhaven.com/a/modern_ceiling_lamp_01) | James Ray Cock | 1100 | 339 |
| 28 | [side_table_01](https://polyhaven.com/a/side_table_01) | James Ray Cock | 980 | 303 |
| 29 | [ceramic_vase_04](https://polyhaven.com/a/ceramic_vase_04) | James Ray Cock | 790 | 243 |
| 30 | [standing_picture_frame_01](https://polyhaven.com/a/standing_picture_frame_01) | James Ray Cock | 860 | 266 |
| 31 | [alarm_clock_01](https://polyhaven.com/a/alarm_clock_01) | Yann Kervran, James Ray Cock | 1149 | 353 |
| 32 | [chinese_armchair](https://polyhaven.com/a/chinese_armchair) | Kirill Sannikov | 1900 | 588 |
| 33 | [chinese_cabinet](https://polyhaven.com/a/chinese_cabinet) | Kirill Sannikov | 2376 | 1258 |
| 34 | [chinese_console_table](https://polyhaven.com/a/chinese_console_table) | Kirill Sannikov | 1748 | 1066 |
| 35 | [chinese_stool](https://polyhaven.com/a/chinese_stool) | Kirill Sannikov | 970 | 299 |
| 36 | [chinese_tea_table](https://polyhaven.com/a/chinese_tea_table) | Kirill Sannikov | 1450 | 448 |
| 37 | [tea_set_01](https://polyhaven.com/a/tea_set_01) | James Ray Cock, Rico Cilliers, Jurita Burger | 3200 | 992 |
| 38 | [ceramic_vase_01](https://polyhaven.com/a/ceramic_vase_01) | James Ray Cock | 820 | 254 |
| 39 | [ceramic_vase_02](https://polyhaven.com/a/ceramic_vase_02) | James Ray Cock | 860 | 266 |
| 40 | [ceramic_vase_03](https://polyhaven.com/a/ceramic_vase_03) | James Ray Cock | 760 | 234 |
| 41 | [antique_ceramic_vase_01](https://polyhaven.com/a/antique_ceramic_vase_01) | James Ray Cock | 1200 | 372 |
| 42 | [metal_tool_chest](https://polyhaven.com/a/metal_tool_chest) | Yann Kervran, John Hutcheson | 1620 | 496 |
| 43 | [metal_stool_02](https://polyhaven.com/a/metal_stool_02) | Ulan Cabanilla | 1080 | 334 |
| 44 | [industrial_wall_lamp](https://polyhaven.com/a/industrial_wall_lamp) | Kuutti Siitonen | 1050 | 323 |
| 45 | [wooden_crate_01](https://polyhaven.com/a/wooden_crate_01) | James Ray Cock | 1120 | 346 |
| 46 | [vintage_spacecraft_instrument](https://polyhaven.com/a/vintage_spacecraft_instrument) | Michał Wiśniewski | 1350 | 446 |
| 47 | [wooden_bucket_01](https://polyhaven.com/a/wooden_bucket_01) | James Ray Cock | 900 | 279 |
| 48 | [GothicCabinet_01](https://polyhaven.com/a/GothicCabinet_01) | Kirill Sannikov | 2800 | 865 |
| 49 | [wooden_bookshelf_worn](https://polyhaven.com/a/wooden_bookshelf_worn) | Ulan Cabanilla | 1938 | 601 |
| 50 | [wooden_display_shelves_01](https://polyhaven.com/a/wooden_display_shelves_01) | James Ray Cock | 2038 | 630 |
| 51 | [vintage_oil_lamp](https://polyhaven.com/a/vintage_oil_lamp) | Monsta3D | 1399 | 433 |
| 52 | [brass_candleholders](https://polyhaven.com/a/brass_candleholders) | Tina | 1899 | 585 |
| 53 | [mantel_clock_01](https://polyhaven.com/a/mantel_clock_01) | Yann Kervran, Rico Cilliers | 1479 | 458 |
| 54 | [vintage_grandfather_clock_01](https://polyhaven.com/a/vintage_grandfather_clock_01) | Yann Kervran, James Ray Cock | 2444 | 752 |
| 55 | [wooden_stool_01](https://polyhaven.com/a/wooden_stool_01) | Kuutti Siitonen | 860 | 265 |
| 56 | [wicker_basket_01](https://polyhaven.com/a/wicker_basket_01) | Kuutti Siitonen | 2470 | 1762 |
| 57 | [wicker_basket_02](https://polyhaven.com/a/wicker_basket_02) | Kuutti Siitonen | 1140 | 352 |
| 58 | [wooden_barrels_01](https://polyhaven.com/a/wooden_barrels_01) | James Ray Cock | 1850 | 559 |
| 59 | [wooden_hammer_01](https://polyhaven.com/a/wooden_hammer_01) | James Ray Cock | 739 | 227 |
| 60 | [wooden_bowl_01](https://polyhaven.com/a/wooden_bowl_01) | Oliver Harries | 680 | 210 |
| 61 | [brass_pot_01](https://polyhaven.com/a/brass_pot_01) | Rico Cilliers | 1020 | 316 |
| 62 | [wooden_lantern_01](https://polyhaven.com/a/wooden_lantern_01) | James Ray Cock | 1220 | 363 |
| 63 | [gothic_coffee_table](https://polyhaven.com/a/gothic_coffee_table) | Ulan Cabanilla | 1749 | 1067 |
