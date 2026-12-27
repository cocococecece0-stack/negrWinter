# Восстановление облака
[C] Ubuntu 24.04 x86_64 для desktop, Godot 4.7.2 stable и соответствующие templates (CI проверяет SHA256); отдельный smoke Godot 4.5 stable. macOS-15/Xcode 26.3 для iOS. Linux не может заменить Xcode. Старый локальный путь не сохранён; рекомендуемый ~/work/negrWinter. Использовать авторизацию GitHub штатным способом, не помещать токены в файлы/команды/логи. Если сеть/checkout недоступны, использовать подключённый GitHub и CI, не имитировать локальный запуск.
```sh
git clone https://github.com/cocococecece0-stack/negrWinter.git ~/work/negrWinter
cd ~/work/negrWinter
git fetch origin
git status --short
git switch -c work/aurelia-next origin/main
bash scripts/bootstrap_cloud.sh
export PATH="$HOME/.local/bin:$PATH"
godot --headless --editor --path . --quit
godot --path . 
godot --path . res://native/morozov_destructible_demo.tscn
```
Bootstrap Linux x86_64, не root, не меняет Git, требует curl/unzip/sha256sum; зависимости при необходимости установить отдельно: sudo apt-get update && sudo apt-get install -y git curl unzip xvfb xauth libgl1-mesa-dri mesa-vulkan-drivers python3-pil ffmpeg. Проверить доступность версии/хэшей по актуальному CI, не обходить mismatch.
## Тесты
```bash
set -eo pipefail
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --editor --path . --quit
for spec in world_state morozov_scene morozov_presentation morozov_route morozov_resume morozov_districts aurelia; do
 timeout 90 godot --headless --fixed-fps 60 --path . --script "res://native/tests/test_${spec}.gd" -- --touch 2>&1 | tee "$spec.log"
 grep -q 'PASS:' "$spec.log"
 if grep -qE '(^| )ERROR:|SCRIPT ERROR:' "$spec.log"; then exit 1; fi
done
timeout 150 godot --headless --path . --script res://native/tests/test_morozov_atlas.gd -- --touch --atlas-test
godot --headless --quit-after 420 -- --touch --smoke
```
Для точного CI 4.5 скачать Godot_v4.5-stable_linux.x86_64.zip из godot-builds/releases/download/4.5-stable, распаковать отдельно, не заменять 4.7.2. Полный набор native/tests/*.gd запускать по godot.yml, проверять exit codes/логи. Изолировать saves через XDG_DATA_HOME.
## Реальные кадры и видео
```bash
timeout 480 xvfb-run -a godot --audio-driver Dummy --path . --rendering-method gl_compatibility --display-driver x11 --resolution 1280x720 --script res://native/morozov_capture.gd -- --touch
# PNG: /tmp/morozov-frames/
timeout 120 xvfb-run -a -s '-screen 0 1600x900x24' env LIBGL_ALWAYS_SOFTWARE=1 godot --audio-driver Dummy --rendering-method gl_compatibility --resolution 1560x720 -- --touch --photo
export VK_ICD_FILENAMES="$(find /usr/share/vulkan/icd.d -name 'lvp_icd*.json' -print -quit)"
timeout 420 xvfb-run -a -s '-screen 0 1280x720x24' godot --audio-driver Dummy --rendering-method mobile --resolution 960x540 -- --touch --motion-demo
ffmpeg -framerate 12 -i /tmp/negrwinter-motion/%04d.png -an -c:v libx264 -crf 20 -pix_fmt yuv420p motion.mp4
```
Последнее видео — основной контур, не автоматически Аурелия. Для видео Аурелии нужна реальная последовательность кадров её сцены (отдельный capture harness в будущей задаче); не выдавать слайдшоу за gameplay. Forward+ и 4K команды в godot.yml. Сохранять renderer, resolution, SHA, лог, PNG/JSON. Проверять изображения глазами; headless не рендерит визуал. CI artifacts доступны через Actions. Software Vulkan медленный, не физический A13.
## Экспорт
```sh
mkdir -p build/linux build/windows
godot --headless --export-release Linux build/linux/negrWinter.x86_64
godot --headless --export-release Windows build/windows/negrWinter.exe
```
iOS: macOS/Xcode, соответствующий ios.zip template, Godot --headless --export-release iOS build/ios/negrWinter.ipa; точные команды ios.yml, xcodebuild generic/platform=iOS arm64 unsigned. Подпись Apple отдельно, не хранить ключи. Bootstrap не запускался в данном аудите (нет Godot/старого облака), только синтаксическая проверка при возможности.

## Дополнение после PR #2
[T] В новой сессии доступен Godot 4.8 на Linux. При недоступном git clone использована копия GitHub по SHA с проверкой идентичности дерева git write-tree и GitHub Git API. Запись через GitHub в отдельную ветку с сохранением родителя и сверкой дерева, без force push. Не публиковать локальную синтетическую историю снимка. Для desktop и iOS добавлены запуски на pull_request, видео и дополнительные desktop-рендеры сохранены для main/dispatch. Smoke включает рендер в CI. Для геометрии, игровой логики и ввода использовать изолированные каталоги сохранений.


## 27.12.2026 — архитектура и улицы четырёх городов

[T] После импорта Godot 4.7.2 для локального повтора на Linux с Xvfb и драйвером Vulkan можно выполнить

```sh
XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a godot --audio-driver Dummy --display-driver x11 --disable-vsync --fixed-fps 60 --rendering-method mobile --resolution 640x360 --script res://tools/city_profile.gd -- --touch
```

Для сравнения с более ранним checkout передайте абсолютный путь к этому же скрипту, оставив текущим каталогом корень сравниваемого проекта с готовым импортом. Камеры entry и brick относятся к Морозову, rain к Аурелии, arch к Синьхаю и court к Ноктису. Указывайте драйвер и версию Godot. Время между кадрами здесь включает CPU и ожидания рендера.

## 27.12.2026 — Морозов, объёмная архитектура кварталов

[T] .github/workflows/morozov-profile.yml проверяет исходный SHA базы PR и тестовое объединение на одном Linux runner. Использует один абсолютный путь к tools/city_profile.gd из версии after, свежий XDG_DATA_HOME на каждый запуск и отдельный импорт обоих проектов. Локально к команде выше добавьте --winter-profile после --touch. Второй рендер — gl_compatibility с LIBGL_ALWAYS_SOFTWARE=1. Пять камер в одинаковом порядке, 12 кадров прогрева и 31 измерение. --fixed-fps 60 задаёт ход симуляции, миллисекунды измеряются между frame_post_draw. Память OS.get_static_memory_usage и RENDERING_INFO_VIDEO_MEM_USED — счётчики движка, не RSS и не пик физической памяти устройства. Обе реализации Mesa программные.
