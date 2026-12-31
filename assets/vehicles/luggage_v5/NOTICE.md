# Крышки багажников и проёмы

Семь кузовов взяты из [парка PR133](../hero_v4/NOTICE.md) на ревизии `7f9b8d3e7a07ce85c89cd3ceef7c17d9b5044bfa`. CARLA Team, Computer Vision Center, CARLA 0.9.16, Dosovitskiy et al., CoRL 2017. Конвертация USD выполнена NEWSLab, National Taiwan University. [Исходный набор и версия](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/tree/38347e26ab35c223492235de06234b614430f664/vehicles). Действует [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Авторы не заявляли об одобрении этой адаптации. Обозначения моделей принадлежат проекту.

Скрипт [bake_luggage.gd](../../../tools/wave5/bake_luggage.gd) отделяет подвижные участки обшивки, остекления, отделки и фонарей по четырём плоскостям. Интерполирует UV и нормали, пересчитывает касательные, проверяет сохранение площади. Файлы Mobile и PC генерируются отдельно. У каждого MeshLibrary метаданные `source_sha256` и `cut`. [Реестр](SHA256SUMS) содержит хеши входных GLB и результатов. Для Courier 30 сохранены исходные створки и выдвижной механизм. Внутренние поверхности, сумка и материалы используют [штатный набор](../hero_v4/NOTICE.md).

Пересборка из корня импортированного проекта выполняется командой `godot --headless -s tools/wave5/bake_luggage.gd`. Проверка доставленного набора выполняется командой `sha256sum -c assets/vehicles/luggage_v5/SHA256SUMS`.
