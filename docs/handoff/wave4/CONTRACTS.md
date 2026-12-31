# Согласование Wave 4 · nw.causal/4.1

База PR119 `ce7b76b7bcc59a249ee4d98aaffaadb18aa1476a`. Интерфейс интеграции задан в `native/core/causal_v4/contract.gd`. Наличие константы ABI само по себе не означает, что пакет подключён. Проверяйте наличие службы в загруженной сцене.

| Пакет | Владелец записи | Точки подключения |
|---|---|---|
|01| Сцены, состояние, маршрутизация, версии, CI | project.godot, export_presets.cfg, native/{main,world_state,morozov_destructible_demo}.gd, native/core, native/release, tools/release |
|02| Рельеф, маркеры, визуальные стадии | native/country, native/horizon, assets/country. Передаёт zone_id, anchor в локальной системе, тип, depot, маршрут и пары visual/collider |
|03| Визуальная погода, VFX | native/environment, sky, shaders. Читает время и front, не пишет сейв |
|04| Герой, машина, камера, контакт | native/transport, animation, avatar. Передаёт impact с постоянным ID контакта |
|05| Виджеты и ввод | native/interface, native/mobile, hud.gd, touch.gd. Читает проекции и отправляет команды |
|06| NPC, свидетели, семья, бизнес, сюжет | native/life, native/campaign. Владеет фактами наблюдения, условиями и отношениями |
|07| Запуск, производительность, аудио и сцены | загрузчик, аудиошина, клипы. Изменения точки входа и gate передаёт патчем 01 |

Общие файлы меняет 01 после проверки входного SHA. Никакой автоматической регистрации автозагрузок. Службу ищите в группе `causal_v4` текущей сцены. Вызовы относятся только к живой сцене. Получатель проверяет ABI и освобождает подписки при выгрузке.

* `submit_command(command: Dictionary) -> Dictionary` возвращает ok, event_id или error. Конструктор Contract.command задаёт словарь. Имена владельцев и типов замкнуты через OWNERS. ID до 100 ASCII знаков, разрешены буквы, цифры, точка, дефис, подчёркивание и двоеточие. Повтор ключа с другим содержанием отклоняется. Запись подписчиком во время публикации запрещена.
* `get_projection(domain: String, stable_id: String) -> Dictionary` и `query_events(filter: Dictionary, limit: int) -> Array` выдают копии. Причины задаются массивом существующих ID в текущей линии. Условия any/all, числовые sum/min/max. Сигналы committed(event), projection_changed(domain,stable_id,diff), rewind_started(transaction_id), rewind_finished(transaction_id) публикует служба.
* Области MOROZOV (0–7), AURELIA (8), XINHAI (9), NOCTIS (10), CORRIDORS при outside. Сдвиг только через Geo.address, обратное преобразование через вычитание Geo.SHIFT[chart]. WORLD от (−4950,−2650) до (7050,9350). Границы ячеек не равны площади застройки. ATLAS имеет собственную систему координат, связь с NOCTIS и ID atlas.gate.0…5, atlas.site.0…3. Оси corridors.axis.00…12 соответствуют Geo.tracks.
* `causal_v4` — аддитивное поле с собственной revision 1, timeline_mutable и chrono_persistent. Старый WorldState версии 1 и локальная история front_v4 сохраняют своих владельцев. Никаких ссылок на Node, байтов медиа, исполняемых выражений или произвольных данных семьи. Один предмет имеет один instance ID, якорь ссылается на него.
