# Four City World Quality V2 · Draft #92

Base PR91 `bed0e82bb2859454e90e8c97280aeb1544331657`. Last code and tests `2a03f673dce8ff11d341cfc94eb4a2fb5c0de7a8`. The PR body identifies the documentation commit. No gameplay captures.

- Reproduced PR91 failure at test_xinhai_line:234. CourtArcades / HangingCitadel / LanternHall ends 188 / 0 / 108 m. The citadel spans the skyline, culled by camera with shadows off. Retained surface and triangle checks. Real Mobile clearance, 16 trees x 2 tiers against four rooms, 169984 vertices, 7232 old hits → 0, minimum margin 0.680 m. Dummy readback now rejected. No tree positions changed here.
- One streamed work area plus fitted wing per active room. Existing walls, seats, moving fronts, samples and save keys retained. Original Blender 4.3.2 fallback, doctor and export smoke passed. Sources in tools/world_quality/rooms.py and transit.py, assets/world_quality. 16 near/far pairs, single surface, UV0 metric and UV2 finish/AO. Existing CC0 Poly Haven maps, authors, URL and hashes in assets/interior_world/SOURCES.json. No additional texture downloads. 97422 triangles summed across separate near room sets, never loaded together.
- Exchange moving saloon lining, ceiling, 20 seats, two seated riders, body and sliding door collision, 12464 triangles. Xinhai luggage rack 2760. Pacific GT actual hinged body/glass/trim both sides. No wholesale ferry, lift, bus, NPC or face redesign.
- Additional lot variants in eight Morozov and four Aurelia districts, four persistent Telecentre caps, aligned office mullions, canal awnings and lanterns, three court tracery variants. No camera range increase. Survey 22381 / 1405 / 140 lots and 24 Noctis piers.
- Godot 4.7.2 passed xinhai_line incl Noctis, touch atlas, market walk, synchronous contacts x4, 17 interior routes (94 inputs, 13 seats, 954 checks), interior save/load and rewind, 137 gallery visits (48/32/36/21 by district, 548 inputs, 5346 checks, ten out of bounds excluded). Vault 41, Salon 39, Roastery 32, Orangery 25. Boarding 2149 rider frames, Exchange, 30/60 Hz ramp and lock, GT touch doors, three touches and handling, ports, stairs, gestures, climate, fronts, surface contacts, 22 prop classes, human layers and steps, world_state, four-city transfers and retention (400 retired tiles released in four laps).
- **Open failure** native/tests/test_xinhai_facades.gd:81. Wall and trim weather uniforms diverge. Check deferred palette copy against environment/daylight.gd interpolation. Not proven new. Lotus texture UID warnings resolve by text path. No ObjectDB warning on paired east exits, independent leak report remains unverified. Stopped at quota before full PC/west comparison, old external save fixture, final CI, rendered dolly and device testing. No iPhone result.

## Camera guide

Mobile touch FOV 68. See tools/horizon/measure.gd QUALITY and tools/horizon/views.gd for exact eye, target, weather or court. Telecentre weather 0, eye (3,18,3971-d) toward (29,26,3971), d 400→150→20 m at 20 m/s. tools/world_quality/motion.gd fixed 60, 1140 headless steps, 25 tiles, peak 253 sectors, cap 94, shell→mid at 221 m then near at 139 m. CPU loop p50/95/99 0.444/1.652/4.104 ms, no visual popping assessment.

Exchange clock 0 dry, offset (8000,0,0), station (-15,10.6,29) to (-10,10.1,26), saloon (-10,10.37,26) to (-8.8,10,21). Xinhai clear at stop z=32, look from (12004.75,9.57,33) toward (12008,9.57,32), board and look along aisle from (12008.3,9.57,32.495). GT native main scene, (3.5,2.88,28.7) toward (3.5,1.18,20), board from either side and switch to cockpit.

Room walk poses in world metres. Use clear preset or corresponding Noctis court. Add 0.65 m to player Y and aim at fit origin +1.25 m Y.

|Room|Profile|Fit origin|Player|
|---|---|---|---|
|morozov/flat01|Study|(-11.68, 0.03, -2.9)|(-13.25093, 0.925246, -2.898334)|
|morozov/flat02|Scullery|(-11.68, 0.03, 6.1)|(-13.25095, 0.925154, 6.10167)|
|morozov/shop|Bakehouse|(18.32, 0.03, -2.9)|(16.74906, 0.925133, -2.898335)|
|morozov/workshop|Repair|(18.32, 0.03, 6.1)|(16.74905, 0.925199, 6.101673)|
|aurelia/0|Vault|(7971.0, -0.07, 39.88789)|(7971.053, 0.83032, 38.36705)|
|aurelia/1|Roastery|(8368.02, -0.07, 23.41653)|(8368.095, 0.830191, 24.93533)|
|aurelia/2|Orangery|(7971.0, -0.07, 438.9212)|(7971.064, 0.830513, 437.3983)|
|aurelia/3|Salon|(8371.0, -0.07, 437.7899)|(8371.063, 0.830201, 436.2673)|
|aurelia/aurelia_exhibit_8200_200|Vault|(8224.35, -0.07, 218.2993)|(8224.435, 0.830333, 219.8185)|
|xinhai/0|Foundry|(11928.4, -0.09, -43.75)|(11928.4, 0.810156, -42.16331)|
|xinhai/1|Porcelain|(12028.4, -0.09, 43.75)|(12028.4, 0.810469, 42.16331)|
|xinhai/2|Meridian|(12128.4, -0.09, -43.75)|(12128.4, 0.810469, -42.16331)|
|xinhai/3|Cordage|(12228.4, -0.09, 43.75)|(12228.4, 0.810469, 42.16331)|
|xinhai/tea|TeaCourt|(11980.0, -0.09, -302.16)|(11980.03, 0.810156, -303.68)|
|noctis/0|Wick|(16003.9, -0.1, 81.15)|(16003.82, 0.800898, 82.66821)|
|noctis/1|Escapement|(16103.9, -0.1, 81.15)|(16103.82, 0.800898, 82.66821)|
|noctis/2|Folio|(16203.9, -0.1, 81.15)|(16203.82, 0.800898, 82.66821)|

## Paired counters

Mobile Vulkan llvmpipe 480×270 scale 1, fixed 60, 12 samples after warm-up, PR91 → V2. Concurrent CPU tests affected times. p95 and p99 are both the sample maximum. Memory is renderer reported MiB. Physics is the physics-to-process interval. Build peak in µs. No viewport readback.

|View|Draws|Primitives|Shadow|MiB|p50 ms|p95/99 ms|Physics µs|Build µs|Resident|
|---|---|---|---|---|---|---|---|---|---|
|bank|37→37|63772→67212|13768→13768|506.9→508.5|430→776|1026→1628|942→1336|1929→1434|25→25|
|saloon|62→65|113781→135688|23433→32148|479.8→501.4|1195→2053|1981→2567|1076→1024|34095→2678|373→373|
|station|68→72|114719→133847|20712→27208|479.7→504.3|1154→1216|1203→1283|1028→5621|34095→2678|373→373|
|xinhai-east-bank|63→63|91992→92068|11598→11598|568.9→582.8|469→665|513→715|452→480|1467→1277|35→35|
|tea|73→73|89509→92553|7882→7882|558.7→559.6|575→1043|688→1257|498→370|1467→1277|35→35|
|upper-spans|57→57|105432→105860|12312→12312|506.2→506.3|384→552|411→752|360→420|0→0|0→0|
|clock|65→65|93255→95991|22474→22474|533.4→533.8|413→393|505→515|501→352|0→0|0→0|
