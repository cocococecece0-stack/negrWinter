// The seven transmissions are checkpoints. Only durable facts are saved.
// Active spells, flight and the collapsing city always start in a safe state.
const saga = (() => {
  const T = Ti,
    vec = (...v) => new T.Vector3(...v),
    tau = Math.PI * 2;
  const key = "nw10.letters",
    storage = () => {
      try {
        return JSON.parse(localStorage.getItem(key) || "{}") || {};
      } catch {
        return {};
      }
    };
  const messages = [
    [
      "Письмо из завтра",
      "Ты сохранил мой приёмник! По твоим часам я исчезла семь лет назад. По моим прошла минута. Видишь золотой циферблат? Ударь метеором. Я вывела всех из башни.",
    ],
    [
      "Дом из вчера",
      "Под фундаментом была наша кухня. Ты всё ещё завариваешь две кружки? Верни башню. В щели между секундами я успею передать координаты.",
    ],
    [
      "Белый шум",
      "В ту ночь я шла за Оррой. Этот небесный кит пробил во льду пять окон. Пролети сквозь них в том же порядке. Слышишь музыку? Так звучит его память.",
    ],
    [
      "Сердце кузни",
      "Семь лет я заводила этот город заново каждый вечер. Страж не даст мне остановиться. Бей молнией в глаз. Когда он вспыхнет, уходи с линии огня.",
    ],
    [
      "Три голоса",
      "Я забыла, как мы смеялись. Найди три записи в саду. Если на последней заговорит папа, спроси его, сколько раз за этот вечер он уже меня хоронил.",
    ],
    [
      "Око рассвета",
      "В две тысячи пятьсот пятьдесят седьмой раз. Столько вечеров я просил часы её вернуть. Я больше не могу. Задержись в Оке на двенадцать секунд и услышь её сам.",
    ],
    [
      "Второе небо",
      "Я здесь, по ту сторону циферблата. Метеор разобьёт часы. У тебя будет завтра, у меня — не знаю. Откат вернёт меня домой на один и тот же вечер. Ты решай.",
    ],
  ];
  const endings = {
    dawn: [
      "Первый рассвет",
      "22:38. За семь лет минутная стрелка впервые сдвинулась. В пустой квартире остывают две чашки. В дверь стучат.",
    ],
    loop: [
      "Вечер на двоих",
      "Ты открываешь дверь. Лика сидит на кухне и заваривает чай. «Семь минут, — говорит она. — Давай на этот раз потанцуем».",
    ],
    tide: [
      "Третья частота",
      "Шесть голосов сливаются в один. Левиафан подхватывает Лику над крышами. Город живёт дальше. У тебя на ладони билет на завтра.",
    ],
  };
  const saved = storage();
  let stage = Number.isInteger(saved.stage) ? Math.max(0, Math.min(7, saved.stage)) : 0;
  let ending = Object.hasOwn(endings, saved.ending) ? saved.ending : null;
  if (stage === 7 && !ending) stage = 6;
  if (stage === 1) stage = 0;
  let step = 0,
    hold = 0,
    hp = 8,
    attack = 2,
    flash = 0,
    incoming = 0,
    timer = 0,
    voice = 0,
    best = Number(saved.best) || 0;
  let runTime = 0,
    firstRing = false,
    fx = 0,
    storyAge = 0,
    reception = 0;
  const record = () => {
    try {
      localStorage.setItem(key, JSON.stringify({ stage, ending, best }));
    } catch {}
  };
  const primary = document.getElementById("begin10");
  const label = () => {
    primary.textContent = stage === 7 ? "Свободный полёт" : stage > 0 ? "Продолжить" : "Начать игру";
  };
  label();
  const scene = new T.Group();
  e.add(scene);
  scene.name = "Семь писем из завтра";
  const chapter = document.createElement("button");
  chapter.id = "episode10";
  chapter.hidden = true;
  chapter.innerHTML = "<span></span><strong></strong><small></small><i><b></b></i>";
  const signal = document.createElement("div");
  signal.id = "signal10";
  signal.hidden = true;
  signal.innerHTML = "<b></b><p></p>";
  const pin = document.createElement("div");
  pin.id = "pin10";
  pin.hidden = true;
  pin.innerHTML = "<i></i><small></small>";
  const burn = document.createElement("div");
  burn.id = "burn10";
  burn.hidden = true;
  document.body.append(chapter, pin, signal, burn);
  const log = document.getElementById("journal10");
  const M = (geo, mat, parent = scene) => {
    const m = new T.Mesh(geo, mat);
    parent.add(m);
    return m;
  };
  const glow = (r, g, b) => new T.MeshBasicMaterial({ color: new T.Color(r, g, b) });
  const gold = glow(3, 1.46, 0.38),
    teal = glow(0.09, 3.1, 2.74),
    pink = glow(3.25, 0.13, 0.24);
  const obsidian = new T.MeshStandardMaterial({
    metalness: 0.79,
    roughness: 0.29,
    color: 0x422d59,
    emissive: 0x230823,
  });
  const relic = new T.OctahedronGeometry(),
    ringGeometry = new T.TorusGeometry(1, 0.022, 7, 80);
  const group = () => {
    const v = new T.Group();
    scene.add(v);
    return v;
  };
  function arc(parent, material, size) {
    const m = M(ringGeometry, material, parent);
    m.scale.setScalar(size);
    return m;
  }
  // The hands have been stuck at 22:37 since Lika disappeared.
  const tower = i.structures[4],
    dialCenter = vec(tower.x, tower.y + tower.height + 7.4, tower.z);
  const clockTower = group(),
    minuteHand = group(),
    hourHand = group(),
    cogs = [];
  const beamGeometry = new T.BoxGeometry(1, 1, 1);
  clockTower.position.copy(dialCenter);
  clockTower.rotation.y = -0.3;
  clockTower.add(minuteHand, hourHand);
  arc(clockTower, gold, 6.8);
  arc(clockTower, teal, 6.25);
  function rod(parent, w, h, x, y, z, mat) {
    const line = M(beamGeometry, mat, parent);
    line.scale.set(w, h, 0.16);
    line.position.set(x, y, z);
    return line;
  }
  rod(minuteHand, 0.15, 5.6, 0, 2.28, 0.5, teal);
  rod(hourHand, 0.32, 3.86, 0, 1.7, 0.75, gold);
  for (let k = 0; k < 12; k++) {
    const theta = (k * tau) / 12;
    const tick = rod(
      clockTower,
      0.23,
      k % 3 ? 0.68 : 1.42,
      Math.sin(theta) * 5.5,
      Math.cos(theta) * 5.5,
      0.1,
      gold,
    );
    tick.rotation.z = -theta;
  }
  for (let k = 0; k < 3; k++) cogs.push(arc(clockTower, k === 1 ? teal : gold, 7.4 + 0.55 * k));
  // A particle wave starts at the clock and circles the surviving city.
  const afterGeo = new T.BufferGeometry(),
    seeds = [];
  for (let k = 1; k <= 1550; k++) {
    const a = k * 2.39996,
      r = Math.sqrt(k / 1550);
    seeds.push(Math.cos(a) * r, 0.6 * Math.sin(a * 4) * r + Math.sin(k * 43) * 0.12, Math.sin(a) * r);
  }
  afterGeo.setAttribute("position", new T.Float32BufferAttribute(seeds, 3));
  const sparks = new T.Points(
    afterGeo,
    new T.PointsMaterial({
      size: 0.54,
      depthWrite: false,
      transparent: true,
      blending: T.AdditiveBlending,
    }),
  );
  sparks.position.copy(dialCenter);
  scene.add(sparks);
  function clockwork() {
    clockTower.visible = (stage <= 1 || stage === 6 || stage === 7) && tower.active;
    const ahead = stage === 7 ? storyAge : 0;
    const minutes =
      37 + (ending === "loop" ? -ahead * 4.2 : ending === "tide" ? ahead * 2 : ahead * 0.5);
    minuteHand.rotation.z = (-tau * minutes) / 60;
    hourHand.rotation.z = (-tau * (10 + minutes / 60)) / 12;
    cogs.forEach((c, k) => {
      c.rotation.y = Math.sin(timer * 0.44 + k) * (0.38 + k * 0.22);
      c.rotation.x = Math.cos(timer * 0.71 + k) * 0.25;
    });
    sparks.visible = stage === 7 && ahead < 14;
    if (sparks.visible) {
      const u = ahead / 14;
      sparks.rotation.y = (ending === "loop" ? -1 : 1) * ahead * 0.6;
      sparks.scale.setScalar(8 + 132 * (ending === "loop" ? (1 - u) ** 2 : Math.sqrt(u)));
      sparks.position.y = dialCenter.y + u * 55;
      sparks.material.color
        .setHex(ending === "tide" ? 0x6dffee : ending === "loop" ? 0xca93ff : 0xffbe66)
        .multiplyScalar(3);
      sparks.material.opacity = Math.min(1, 6 * (1 - u));
    }
  }
  const gate = group(),
    boss = group(),
    echo = group(),
    beacon = group();
  const ice = [
    [-92, 91, -791],
    [-92, 111, -840],
    [-65, 127, -883],
    [-13, 131, -904],
    [42, 116, -918],
  ].map((v) => vec(...v));
  const garden = [
    [-822, 34, 164],
    [-852, 44, 194],
    [-883, 56, 159],
  ].map((v) => vec(...v));
  const heart = vec(849, 65, -110),
    sun = vec(112, 79, 846);
  const ring = arc(gate, teal, 9),
    halo = arc(gate, gold, 9.9);
  const previews = ice.map((pt) => {
    const m = arc(scene, gold, 8.9);
    m.position.copy(pt);
    return m;
  });
  const particles = new T.BufferGeometry(),
    dots = [];
  for (let n = 0; n < 137; n++) {
    const a = n * 2.41;
    const r = 8.8 + Math.sin(n * 61.32) * 1.65;
    dots.push(Math.cos(a) * r, Math.sin(a) * r, Math.sin(n * 0.75) * 1.6);
  }
  particles.setAttribute("position", new T.Float32BufferAttribute(dots, 3));
  const constellation = new T.Points(
    particles,
    new T.PointsMaterial({ color: 0xffe3a2, size: 0.21, transparent: true, opacity: 0.8 }),
  );
  gate.add(constellation);
  const heartMesh = M(new T.IcosahedronGeometry(4, 1), obsidian, boss);
  const eye = M(new T.SphereGeometry(1.32, 24, 16), pink, boss);
  eye.position.z = 3.44;
  const arms = [];
  for (let n = 0; n < 12; n++) {
    const a = (n * tau) / 12,
      m = M(relic, n % 3 === 0 ? gold : obsidian, boss);
    m.scale.set(0.97, 3.51, 1.43);
    m.rotation.z = a - Math.PI / 2;
    m.position.set(6.9 * Math.cos(a), 6.9 * Math.sin(a), 0);
    arms.push(m);
  }
  const dial = arc(boss, pink, 5.3),
    rim = arc(boss, gold, 9.2);
  const shell = M(relic, teal, echo);
  shell.scale.set(1.52, 4, 1.52);
  const band = arc(echo, gold, 3.15);
  band.rotation.y = 0.5;
  const band2 = arc(echo, teal, 4.21);
  band2.rotation.x = -0.6;
  const sunRing = arc(beacon, gold, 19);
  sunRing.rotation.x = -Math.PI / 2;
  const sunAura = arc(beacon, teal, 18);
  sunAura.rotation.x = -Math.PI / 2;
  const star = M(new T.IcosahedronGeometry(1.83, 1), gold, beacon);
  const orb = M(new T.SphereGeometry(0.84, 12, 10), pink);
  const projectile = vec(),
    velocity = vec();
  const pointer = vec();
  function goal() {
    if (!realm.active) return null;
    const point = (p, name) => ({ x: p.x, y: p.y, z: p.z, name });
    if (stage === 0 || stage === 1 || stage === 6) return point(dialCenter, "Башня часов");
    if (stage === 2) return point(ice[step], "Ледяной собор");
    if (stage === 3) return point(heart, "Кузня титанов");
    if (stage === 4) return point(garden[step], "Сад левиафана");
    if (stage === 5) return point(sun, "Око рассвета");
    return null;
  }
  function entry() {
    return stage === 7 ? endings[ending] : messages[stage];
  }
  function speak(text, who = "ЛИКА", duration = 8) {
    signal.firstChild.textContent = who + "   /   22:37";
    signal.lastChild.textContent = text;
    voice = duration;
    signal.hidden = false;
  }
  function intro() {
    const name = stage === 5 ? "ОТЕЦ" : stage === 7 ? "ЭПИЛОГ" : "ЛИКА";
    speak(entry()[1], name, stage === 7 ? 19 : 10.5);
  }
  function setStage(n) {
    stage = n;
    step = 0;
    hold = 0;
    incoming = 0;
    attack = 2.7;
    hp = 8;
    fx = 0.75;
    storyAge = 0;
    if (n === 2) {
      firstRing = false;
      runTime = 0;
    }
    record();
    label();
    reception = 0;
    intro();
    if (n >= 2) combat.save(n === 7 ? 350 : 85);
    if (n === 3) combat.select(4);
    if (n === 6) {
      combat.select(2);
      if (!i.structures[4].active) combat.rebuild(true);
    }
    if (n === 7) finalSky();
  }
  function finalSky() {
    o.setMode(ending === "dawn" ? "clear" : ending === "tide" ? "night" : "drizzle");
    weatherLock = true;
    document.getElementById("sky8").textContent = "Фиксированная";
  }
  function begin() {
    if (stage === 1) stage = 0;
    step = 0;
    hold = 0;
    hp = 8;
    incoming = 0;
    attack = 2.7;
    firstRing = false;
    runTime = 0;
    reception = 1.8;
    storyAge = timer = 0;
    voice = 0;
    log.hidden = true;
    label();
    if (stage >= 2 && stage <= 5) travelFar(stage - 2);
    if (stage === 3) combat.select(4);
    if (stage === 7) {
      finalSky();
      storyAge = 16;
    }
  }
  function respawn() {
    incoming = 0;
    if (stage === 3 || stage === 5) {
      travelFar(stage - 2);
      attack = 3.3;
      hold = Math.max(0, hold - 2);
    } else realm.visit(0);
    X.toast("Щит восстановлен · ещё одна попытка");
  }
  function restart() {
    if (!realm.active) return;
    stage = step = hold = 0;
    ending = null;
    record();
    weatherLock = false;
    document.getElementById("sky8").textContent = "Авто";
    combat.restore();
    combat.start(true);
    begin();
    Xe();
  }
  function journal() {
    if (!realm.active || X.mapOpen()) return;
    if (d === "play") {
      ve();
      log.hidden = true;
    }
    log.hidden = !log.hidden;
    if (log.hidden) return;
    log.replaceChildren();
    const note = (name, text) => {
      const caption = document.createElement("strong"),
        p = document.createElement("p");
      caption.textContent = name;
      p.textContent = text;
      log.append(caption, p);
    };
    note(
      "Печати   " + realm.stats().found + " / 6",
      best
        ? "Рекорд в кольцах · " + best.toFixed(1) + " с"
        : "Собери все печати, чтобы открыть третий финал.",
    );
    if (stage === 7) note(...entry());
    note(
      "Орра и шесть печатей",
      "Пройди через кольцо за спиной на Башне прилива. Следующие врата ведут по цепочке от острова к острову. Шесть печатей удвоят силу магии и откроют Молнию для последнего выбора.",
    );
    if (stage === 2)
      note(
        "Полёт",
        ri
          ? "Нажми «Взлёт». Отклони стик вперёд и направляй камеру пальцем. Кнопка прыжка поднимает выше."
          : "V раскрывает крылья. Удерживай W и направляй полёт мышью. Пробел поднимает, Z опускает.",
      );
    for (let n = Math.min(stage, 6); n >= 0; n--)
      note("0" + (n + 1) + "   " + messages[n][0], messages[n][1]);
    if (stage === 7) {
      const replay = document.createElement("button");
      replay.dataset.act = "restart10";
      replay.textContent = "Начать кампанию заново";
      log.prepend(replay);
    }
    log.parentElement.closest(".w2-sheet")?.scrollTo(0, 0);
  }
  chapter.onclick = journal;
  function cast(weapon, hit) {
    if (!realm.active || d !== "play") return false;
    if (stage === 3 && G.distanceTo(heart) < 112) {
      const v = pointer.subVectors(boss.position, t.position).normalize();
      if (weapon !== 4 && t.getWorldDirection(velocityAim).dot(v) < 0.94) return false;
      if (weapon === 3) return false;
      const amount = weapon === 2 ? 3 : weapon === 1 ? 0.42 : weapon === 0 ? 1.62 : 1;
      hp -= amount * realm.bonus;
      flash = 0.36;
      combat.surge(G.clone().add(vec(0, 0.13, 0)), boss.position.clone());
      combat.shock(boss.position.clone(), 0.77);
      if (hp <= 0) {
        combat.shock(boss.position.clone(), 3);
        setStage(4);
      }
      return true;
    }
    if (stage === 6 && G.distanceTo(dialCenter) < 155 && [2, 3, 4].includes(weapon)) {
      if (!i.structures[4].active) {
        combat.rebuild(true);
        X.toast("Башня возвращается · затем выбери финал");
        return true;
      }
      if (weapon === 2 && hit.building?.id !== 4) {
        X.toast("Направь метеор на Башню часов");
        return true;
      }
      if (weapon === 4 && realm.stats().found < 6) {
        X.toast("Для третьего финала нужны все шесть печатей");
        return true;
      }
      ending = weapon === 2 ? "dawn" : weapon === 3 ? "loop" : "tide";
      combat.surge(G.clone(), vec(195, 101, 255));
      if (weapon === 3 && !i.structures[4].active) combat.rebuild(true);
      setStage(7);
      return weapon !== 2;
    }
    return false;
  }
  const velocityAim = vec();
  function flightCourse(dt) {
    const pt = ice[step];
    if (firstRing) runTime += dt;
    gate.position.copy(pt);
    gate.lookAt(ice[step + 1] || vec(90, 114, -933));
    halo.rotation.y = 0.2 * Math.sin(timer * 3);
    constellation.rotation.z = timer * 0.5;
    previews.forEach((m, n) => {
      m.visible = n > step;
      m.lookAt(ice[n + 1] || vec(90, 114, -933));
    });
    if (G.distanceTo(pt) < 10.85 && O.airborne) {
      if (!firstRing) {
        firstRing = true;
        runTime = 0;
      }
      step++;
      fx = 0.49;
      combat.shock(pt, 0.45);
      if (step === ice.length) {
        if (best === 0 || runTime < best) best = runTime;
        X.toast("Собор · " + runTime.toFixed(1) + " с");
        setStage(3);
      }
    }
  }
  function guardian(dt) {
    boss.position.copy(heart);
    boss.position.y += Math.sin(timer * 1.75) * 2;
    boss.lookAt(G);
    heartMesh.rotation.y = timer;
    const distance = G.distanceTo(heart);
    flash = Math.max(0, flash - dt);
    eye.scale.setScalar(1 + flash * 1.54);
    dial.scale.setScalar(4.94 + Math.sin(timer * 4) * 0.44);
    arms.forEach((m, n) => {
      m.position.z = Math.cos(timer * 2 + n * 0.55) * 1.82;
      m.rotation.y = timer * 0.8;
    });
    if (distance < 112) {
      attack -= dt;
      rim.material = attack < 0.82 ? pink : gold;
      if (attack <= 0) {
        projectile.copy(boss.position);
        velocity.subVectors(G, projectile).normalize().multiplyScalar(28);
        attack = hp < 4 ? 2.65 : 3.42;
        incoming = 3.4;
      }
    }
    if (incoming > 0) {
      incoming -= dt;
      projectile.addScaledVector(velocity, dt);
      orb.position.copy(projectile);
      if (projectile.distanceTo(G) < 3.2) {
        combat.shock(projectile.clone(), 0.81);
        incoming = 0;
        combat.wound(24);
      }
    }
  }
  function memory() {
    echo.position.copy(garden[step]);
    echo.rotation.y = timer;
    band2.rotation.x = timer * 1.15;
    if (G.distanceTo(echo.position) < 9.7) {
      combat.surge(G.clone(), echo.position.clone());
      speak(
        [
          "Беги к воде! Я нашла дорожку из звёзд.",
          "Скажи папе, что я в порядке. Я скоро буду дома.",
          "Это папа. В её комнате давно никого нет.",
        ][step],
        "ПАМЯТЬ",
        4,
      );
      step++;
      fx = 0.5;
      if (step === 3) {
        setStage(5);
        reception = 3.9;
        speak("Папа, сколько раз ты уже прощался со мной?", "ПАМЯТЬ", 3.85);
      }
    }
  }
  function sync(dt) {
    beacon.position.copy(sun);
    sunAura.position.y = 2.6 * Math.sin(timer * 2);
    star.rotation.y = timer;
    const dist = G.distanceTo(sun);
    if (dist < 19) {
      hold += dt;
      attack -= dt;
      if (attack <= 0) {
        // The wave expands from the central focus. Fly above its plane to evade it.
        attack = 2.75;
        if (Math.abs(G.y - sun.y) < 4.5) {
          combat.wound(19);
          combat.shock(G.clone(), 0.55);
        }
      }
      sunRing.material = attack < 0.65 ? pink : gold;
    } else hold = Math.max(0, hold - dt * 0.32);
    sunAura.scale.setScalar(1 + Math.max(0, 2.75 - attack) * 6.6);
    if (hold >= 12) setStage(6);
  }
  function hud(dt) {
    const info = goal(),
      dist = info ? G.distanceTo(pointer.set(info.x, info.y, info.z)) : 0;
    let action = "",
      ratio = 0;
    const cast = ri ? "Нажми прицел" : "ЛКМ или F";
    if (stage === 0)
      action =
        combat.stats().weapon === 2
          ? "Метеор в башню  ·  " + cast
          : ri
            ? "Выбери «Метеор»"
            : "3 → F  ·  Метеор в башню";
    if (stage === 1)
      action = combat.stats().rewind
        ? "Башня восстанавливается"
        : ri
          ? "Выбери «Откат» и нажми прицел"
          : "4  →  F   ·   Верни башню";
    if (stage === 2) {
      action = realm.flying
        ? "Кольца  " + step + " / 5   ·   " + runTime.toFixed(1) + " с"
        : ri
          ? "Взлёт  →  Кольца  " + step + " / 5"
          : "V + W  →  Кольца  " + step + " / 5";
      ratio = step / 5;
    }
    if (stage === 3) {
      action = "Молния в Стража   ·   " + Math.max(0, Math.ceil((hp / 8) * 100)) + "%";
      ratio = hp / 8;
    }
    if (stage === 4) {
      action = "Собери голоса   " + step + " / 3";
      ratio = step / 3;
    }
    if (stage === 5) {
      action = "Внутри Ока   ·   " + Math.max(0, 12 - hold).toFixed(1) + " с";
      ratio = hold / 12;
    }
    if (stage === 6)
      action = realm.stats().found === 6 ? "Метеор, Откат или Молния" : "Метеор или Откат";
    if (stage === 7) action = "Финал   ·   " + entry()[0];
    const far =
      dist >
      (stage === 6
        ? 155
        : stage === 2
          ? 190
          : stage === 3
            ? 110
            : stage === 4
              ? 135
              : stage === 5
                ? 95
                : 165);
    if (far)
      action =
        (ri ? "Карта" : "M") +
        "  →  " +
        (stage === 0 || stage === 1 || stage === 6 ? "Башня прилива" : info.name);
    const tile = chapter.children;
    tile[0].textContent =
      stage === 7 ? "ЭПИЛОГ   /   МИР ОТКРЫТ" : "ПИСЬМО  0" + (stage + 1) + " / 07   ·   " + entry()[0];
    tile[1].textContent = action;
    tile[2].textContent =
      "Печати  " + realm.stats().found + " / 6   ·   " + (ri ? "Журнал ›" : "J   Журнал");
    tile[3].hidden = !(stage >= 2 && stage < 6 && !far);
    tile[3].firstChild.style.width = Math.max(0, Math.min(1, ratio)) * 100 + "%";
    pin.hidden = !info || (!far && [0, 1, 6].includes(stage)) || dist < 10;
    if (!pin.hidden) {
      const dx = info.x - t.position.x,
        dz = info.z - t.position.z;
      const angle = Nb(Math.atan2(-dx, -dz) - Ee);
      t.updateMatrixWorld();
      pointer.set(info.x, info.y, info.z).project(t);
      const behind = pointer.z > 1;
      const px = behind
        ? angle > 0
          ? 0.07
          : 0.93
        : Math.min(0.92, Math.max(0.08, 0.5 + 0.5 * pointer.x));
      const py = behind ? 0.51 : Math.min(0.68, Math.max(0.27, 0.5 - 0.5 * pointer.y));
      pin.style.left = 100 * px + "%";
      pin.style.top = 100 * py + "%";
      pin.lastChild.textContent = Math.round(dist) + " м";
      pin.style.setProperty("--arrow", Math.atan2(px - 0.5, 0.5 - py) + "rad");
    }
  }
  function update(play, dt, now) {
    const active = realm.active;
    scene.visible = active;
    if (active && stage === 7) veil9.value = ending === "dawn" ? 3 : ending === "tide" ? 4 : 2;
    chapter.hidden = burn.hidden = !active || !play;
    signal.hidden = pin.hidden = true;
    if (!active || !play) return;
    clockwork();
    storyAge += dt;
    timer += dt;
    if (reception > 0 && (reception -= dt) <= 0) intro();
    if (voice > 0) {
      voice -= dt;
      signal.hidden = false;
    }
    fx = Math.max(0, fx - dt);
    burn.style.opacity = bo ? 0 : fx;
    const stats = combat.stats();
    if (stage === 0 && !i.structures[4].active) setStage(1);
    if (stage === 1 && i.structures[4].active && !stats.rewind) setStage(2);
    gate.visible = stage === 2;
    boss.visible = stage === 3;
    echo.visible = stage === 4;
    beacon.visible = stage === 5;
    previews.forEach((v) => (v.visible = false));
    if (stage === 2) flightCourse(dt);
    else if (stage === 3) guardian(dt);
    else if (stage === 4) memory();
    else if (stage === 5) sync(dt);
    orb.visible = stage === 3 && incoming > 0;
    hud(dt);
  }
  return {
    begin,
    update,
    cast,
    respawn,
    goal,
    journal,
    restart,
    stats: () => ({ stage, step, hold, hp, best, ending, goal: goal() }),
  };
})();
