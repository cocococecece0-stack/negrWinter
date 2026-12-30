# База улиц v4

Ветка `work/lived-in-world-detail-v4` ответвлена от `work/four-city-streets-and-silhouettes-v3` на `355b941227c26d9b54e26694982f8fc10af0712b`. Предок #107 проверен через `git merge-base --is-ancestor 7ec51e745f0c3b53ff49ab455470ae35d787bffb HEAD`. Из #106 (`5edd79fb50f20da88988d458f438e90eeda0d2b7`) взято художественное направление, из #108 (`4e71056810fe7dc51cf7273a1d3f9ab85b13d307`) проверены якоря. Изменения соседних веток не включены.

Godot 4.7.2 stable ed1daf0bf, Linux x86-64. Сначала импортировать проект. Для A/B на одном checkout из корня запустить следующую команду, затем повторить без `--bare`. Для проверки одной позиции заменить `--all` именем из `native/world/details/sites.gd`.

```bash
XDG_DATA_HOME=$(mktemp -d) godot --display-driver x11 --rendering-method mobile --resolution 640x360 --audio-driver Dummy --disable-vsync --disable-render-loop --fixed-fps 60 -s tools/qa/world_detail_v4/bench.gd -- --touch --bare --all
```

Базовая сцена загружает штатный мир, вторая наследует его и добавляет один узел. Данные теста живут в отдельном профиле. Управление камерой в bench относится только к замерам. Для отладочных PNG передайте переменную V4_CAPTURES с абсолютным путём к уже созданной папке вне дерева Git. Нагрузку измеряют до чтения кадра.
