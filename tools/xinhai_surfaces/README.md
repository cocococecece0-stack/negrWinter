# Синьхай · проверка покрытий в Godot 4.7.2

`capture.gd` открывает игровую сцену с временным сохранением и переходит в
Синьхай через карту. Высота в VIEWS задана для объектива. Нулевая точка
соответствует (12000, 0, 0). Расстановка, небо, тени, обзор и профиль взяты
из самой игры. Скрипт скрывает HUD, руки и сенсорные кнопки. После переноса камеры
он прогревает эмиттер на один срок жизни капли с фиксированным seed 93415.
Это только настройка съёмки, общая для обеих версий.

Один и тот же скрипт запускается на базе PR #50 и на проверяемом коммите.
Пример для Linux с Xvfb и драйвером Vulkan. Выполните в корне нового checkout.
Оба дерева должны быть импортированы одной версией Godot через
`godot --headless --editor --import --quit`. Каталог вывода должен быть новым.

```bash
set -euo pipefail
test "$(git -C ../baseline rev-parse HEAD)" = b8d4cbcc6946ae7fa356605d21aaf8059edf3038
root="$PWD"
out="$(mktemp -d "$root/../xh-XXXXXX")"
export XDG_DATA_HOME="$out/data"
mkdir "$XDG_DATA_HOME"
for method in mobile forward_plus gl_compatibility; do
    flags=(--touch)
    driver=vulkan
    if [[ $method == forward_plus ]]; then flags=(); fi
    if [[ $method == gl_compatibility ]]; then driver=opengl3; fi
    for version in before after; do
        work="$root"
        if [[ $version == before ]]; then work="$root/../baseline"; fi
        XH_OUTPUT="$out/$method-$version" xvfb-run -a godot --path "$work" \
          --display-driver x11 --audio-driver Dummy --disable-vsync --fixed-fps 60 \
          --rendering-driver "$driver" --rendering-method "$method" --resolution 960x540 \
          --script "$root/tools/xinhai_surfaces/capture.gd" -- "${flags[@]}" \
          > "$out/$method-$version.log" 2>&1
    done
    python3 tools/xinhai_surfaces/compare.py "$out/$method-before.log" \
      "$out/$method-after.log" > "$out/$method.csv"
done
```

По умолчанию прогрев занимает 18 кадров, замер — 25 интервалов между
`frame_post_draw`. Сырые отсчёты в микросекундах, p95 по ближайшему рангу.
`--fixed-fps` задаёт шаг симуляции. Время по настенным часам включает CPU и
ожидание рендера. PNG читается после замера. Запускайте пары последовательно
без параллельного импорта. `--touch` выбирает настройки игрового мобильного
профиля. Характеристики iPhone требуют замера на устройстве.

Для осмотра подмножества камер задайте, например, `XH_VIEWS=drain,rails`.
`XH_WARMUP` и `XH_SAMPLES` меняют число кадров. Для видео задайте
`XH_MOVIE=96`, `XH_OUTPUT` и `--fixed-fps 24`. Камера пройдёт одну траекторию
днём, ночью и в дождь. Серии `day_%04d.png`, `night_%04d.png`, `rain_%04d.png`
предназначены для сборки видео с той же частотой, без интерполяции.

### Отражение контрольного объекта

В отдельной сцене красный параллелепипед перемещается слева направо и исчезает.
Шейдер получает только цвет и, на поддерживаемых профилях, глубину кадра.
Скрипт ищет красный цвет ниже силуэта объекта. Он проверяет площадь, смещение
центра отражения и отсутствие остатка после скрытия. Fast и Compatibility
должны пройти без красного при любом положении объекта.

```bash
control() {
    xvfb-run -a godot --audio-driver Dummy --disable-vsync --fixed-fps 60 \
      --resolution 640x360 --rendering-method "$1" \
      --script res://tools/xinhai_surfaces/reflection_test.gd
}
control mobile
XH_MSAA4=1 control mobile
control forward_plus
XH_FAST=1 control mobile
control gl_compatibility
```

При MSAA 2× у Mobile на тестовом llvmpipe буфер глубины давал только дальнюю
плоскость. Этот профиль использует один отсчёт текущего непрозрачного кадра
с оценкой расстояния до берега, моста или причала. Параллакс приближённый.
При MSAA 4× используются лучи по глубине. За границей видимого кадра
оба пути переходят к освещению от неба. Прозрачные объекты в копию не попадают.

### Физический образец в Blender и Godot

`blender_kit.py` строит контрольный фрагмент 2 × 3,073 м в Blender 5.3.1.
Отдельный UV-слой Photo использует фактические размеры сканов. Bake содержит
непересекающиеся острова с полями для фильтрации. У нормалей тангентное
пространство и зелёный канал +Y. Cycles запекает цвет без освещения,
нормали и контактное затенение. В красном канале ORM затенение геометрии
умножено на AO скана. Зелёный хранит шероховатость, синий — металличность.

Запуск из игрового checkout с отдельным деревом PR #46 и Godot 4.7.2 в PATH.
Генератор каждой версии упрощает геометрию до развёртки. При экспорте
оставляйте `--ratio 1`, иначе повторное упрощение разрушит тонкие рёбра.
Кэш, карты, BLEND и GLB остаются вне Git.

```bash
author="$(cd ../blender46 && pwd)"
bash "$author/tools/blender/cloud.sh" smoke
out="$(mktemp -d "$PWD/../xh-kit-XXXXXX")"
bash tools/xinhai_surfaces/build_kit.sh "$author" "$out"
XH_OUTPUT="$out/review" xvfb-run -a godot --path "$out/godot" \
  --audio-driver Dummy --rendering-method mobile --resolution 1024x800 \
  --script res://kit_check.gd
```

| Образец | Треугольники | Атлас | Особенности |
|---|---:|---:|---|
| pc | 6 064 | 2048² | Фаски, крепёж в два уровня |
| mobile | 1 536 | 1024² | Сохранены V-образные прорези и головки |
| mobile_far | 544 | 512² | Крупный шаг рёбер, упрощённая головка рельса |

`native/xinhai_surfaces/stone_reference.tres` — нейтральный ORMMaterial3D
для плоскости 2 × 2 м с UV от 0 до 1. Для оценки масштаба и каналов
в редакторе используйте его без дождя и тональной коррекции поверхности.
GLB предназначены для сверки материала и профилей в отдельном проекте.
Игровая сцена не загружает всю тестовую сборку или атлас для каждой плитки.
