# Синьхай V4

Инструменты не меняют настройки основного проекта. Тесты требуют Godot 4.7.2 и импортированных ресурсов. Для первого импорта нужна команда `godot --headless --editor --import --quit`. Используйте отдельный XDG_DATA_HOME. Прогон работает с тестовым миром и не должен читать пользовательские настройки.

## Счётчики

`counters.gd` устанавливает 20 камер, выбирает штатный режим погоды и читает только счётчики RenderingServer и Viewport. Координаты заданы относительно центра Синьхая. Сценарий не сохраняет изображения. Обе ревизии используют один и тот же файл из ветки V4. При запуске из Linux под Xvfb нужен настоящий оконный Vulkan, без `--headless`.

```bash
set -eu
script="$PWD/tools/xinhai_v4/counters.gd"
logs="$(mktemp -d)"
measure_xinhai_viewport() {
    project="$1"
    label="$2"
    method="$3"
    shift 3
    (
        cd "$project"
        export XDG_DATA_HOME="$logs/data-$method"
        mkdir -p "$XDG_DATA_HOME"
        echo "SOURCE $(git rev-parse HEAD)"
        xvfb-run -a godot --audio-driver Dummy --disable-vsync --resolution 800x450 \
            --fixed-fps 60 --rendering-method "$method" --script "$script" -- "$@"
    ) > "$logs/$label-$method.log" 2>&1
}
for label in base after; do
    project="$PWD"
    if [ "$label" = base ]; then project="$PR63_CHECKOUT"; fi
    measure_xinhai_viewport "$project" "$label" mobile --touch
    measure_xinhai_viewport "$project" "$label" forward_plus
done
python3 tools/xinhai_v4/report.py "$logs"/{base,after}-mobile.log \
    "$logs"/{base,after}-forward_plus.log > "$logs/paired.csv"
```

Укажите абсолютный путь к отдельному checkout PR63 в переменной `PR63_CHECKOUT`. Не задавайте `XH_VIEWS`, `XH_WARMUP` или `XH_SAMPLES` для сравнения с таблицей PR. Единичный запуск можно ограничить, например `XH_VIEWS=rails,lotus`. Строгая проверка пары требует все 20 камер в одинаковом порядке, совпадающие настройки и два разных SHA. Она отклоняет логи с ошибками. `--fixed-fps` задаёт шаг симуляции. Интенсивность работы CPU влияет на интервалы между кадрами программного Vulkan. Каждый замер содержит восемь интервалов после десяти кадров прогрева.

## Материалы и модель

В корне проекта выполните `python3 tools/xinhai_v4/audit.py --cache`. Скрипт проверяет артефакты импорта на диске, mips в настройках, размеры, UV и бинарное содержимое атласа. Без `--cache` проверяются только файлы в Git.

Навершие разработано для каменных стоек на восьми мостиках Садов. Единицы модели — метры, ось Z в Blender направлена вверх. Высота 218 мм. Профиль образован кольцами с восемью лепестками. Ширина фасок 1,8 мм на исходной отливке, острые рёбра от 37°, Weighted Normal. Cycles переносит фотографическую основу без теней через Emit, нормаль высокого разрешения и AO на UV низкополигональной модели. Красный канал ORM содержит окклюзию, зелёный — шероховатость, синий — долю металла. Карты данных линейные. NumPy применяется к буферу уже запечённых пикселей. Источник металла [Metal Plate 02](https://polyhaven.com/a/metal_plate_02), Rob Tuytel, [CC0](https://polyhaven.com/license). [SHA-256 исходных файлов](../../assets/xinhai_world/SOURCES.json).

Для воспроизведения нужны переменная `PR46_CHECKOUT` с абсолютным путём к PR46 и локальные скиллы из PR48. Запускайте из игрового checkout.

```bash
set -eu
cloud="$PR46_CHECKOUT/tools/blender/cloud.sh"
out="$(mktemp -d)"
validator="$PWD/.agents/skills/negrwinter-image-to-3d/scripts/validate.py"
bash "$cloud" run "$PWD/tools/xinhai_v4/lotus.py" -- "$out"
bash "$cloud" run "$validator" -- --blend "$out/Lotus.blend" --collections LOW \
    --require-uv --budget-tris 700 --out "$out/validate.json"
for tier in mobile pc mobile_far; do
    ratio=1
    if [ "$tier" = mobile_far ]; then ratio=.56; fi
    bash "$cloud" export "$out/Lotus.blend" "$out/lotus_$tier.glb" --profile "$tier" --ratio "$ratio"
done
```

В игру попадает общий `assets/xinhai/v4/lotus.glb`. При импорте Godot извлекает текстуры из GLB рядом с моделью. Сохраняйте параметры ASTC/BPTC и mipmaps в их .import. Финальная проверка выполняется командой `godot --headless --fixed-fps 60 --script native/tests/test_xinhai_gardens.gd -- --touch`. После успешного прогона в логе должны отсутствовать ошибки и присутствовать строка PASS. Указание --touch в headless проверяет логику выбора ассетов, а для проверки рендерера служит запуск Vulkan выше.
