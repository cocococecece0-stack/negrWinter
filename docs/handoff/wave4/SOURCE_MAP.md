# Точки входа Wave 4

Владелец общих сцен, профиля, схемы, жизненного цикла и проверок выпуска — пакет 01. Данные координат принадлежат native/country/geo.gd. WORLD остаётся Rect2(-4950, -2650, 12000, 12000). Карта хранит городские координаты с прежним Geo.SHIFT. Атлас с Кузней имеет отдельную систему координат. Положение ворот нельзя использовать как индекс города.

| Ответственный | Файлы и граница записи |
|---|---|
|01|project.godot → native/core/boot/BootShell.tscn → native/main.tscn. Команда карты M и 8 открывает native/morozov_destructible_demo.tscn. На каждую игровую сцену приходится один CausalWorld. Общий идентификатор nw.causal/4.1 доступен как ABI и abi().|
|01|native/world_state.gd хранит состояния объектов и историю. native/core/save_v4/codec.gd проверяет causal_v4. native/release/atomic.gd отвечает за замену файла, native/interface/session.gd и native/campaign/slots.gd выбирают билет. Профиль Атласа читается отдельно.|
|01 + 02|native/core/regions_v4/{registry,network}.gd связывает районы, подходы и зоны. native/core/causal_v4/{pulse,zone,responders}.gd читает ledger. Фасад нельзя удалять при повреждении одного пролёта. Активная коллизия принадлежит загруженной зоне.|
|03|native/rendering/v4/director.gd и native/rendering/wave4 читают время, климат и состояние вида. Оригинал материала и погодный экземпляр остаются связаны. Фоторежим не владеет часами.|
|04|native/actors/port.gd передаёт запросы inventory и damage. native/arsenal/kit.gd сохраняет совместимость пяти клавиш. native/animation_v2/director.gd предоставляет borrow_camera и release_camera. Автомобиль принадлежит native/coupe.gd.|
|05|native/hud.gd, native/touch.gd, native/mobile/field.gd → native/interface/hub.gd → settings, phone, atlas. У возможности на телефоне есть область действия из билета, региона и временной ветви.|
|06|native/living_v4/director.gd установлен под CausalWorld/Neighborhood. Контракт nw.ui/1 предоставляет ui_snapshot и ui_request. Только авторизованные возможности переходят в команды. Решения сценария остаются у native/campaign/director.gd.|
|07|native/core/boot/{shell,entry,live}.gd, native/core/packs, native/core/perf, native/cinematics_v2. Запуск и память принадлежат оболочке, монтаж и звук живут в сцене. Удалённый каталог не развёрнут.|

Изменения общих файлов переносит координатор после проверки merge-base. Патчи activation и living/link уже учтены, повторно их накладывать нельзя. Дальнейшие интеграции должны сохранять обе точки входа, один слот и одну сцену-источник событий.
