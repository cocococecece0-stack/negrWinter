// Islands share the city's roof and collision queries, so walking,
// falling, powered flight and the existing web use the same surface.
const realm = (() => {
  const T = Ti,
    world = new T.Group(),
    clock = { value: 0 },
    tau = 2 * Math.PI;
  world.name = "The Estuary of Stars";
  e.add(world);
  let active = false,
    flying = false,
    lock = 0,
    zone = -1,
    elapsed = 0;
  const discovered = new Set(),
    rings = [],
    islands = [],
    nodes = [];
  const zones = [
    [170, 94, 338, 19, 0x42eee3, "Башня прилива", -0.3, 0.28],
    [49, 61, 91, 26, 0xec8cff, "Сад сумерек", 1.05, 0.09],
    [-300, 56, 119, 21, 0x66caff, "Маяк за гранью", -1.25, 0.08],
    [-207, 93, -194, 25, 0xffac48, "Пепельный трон", -0.58, 0.1],
    [113, 126, -268, 27, 0x86ffd5, "Роща ветра", -2.02, 0.12],
    [307, 109, 132, 20, 0xfa698d, "Сердце затмения", 2.55, 0.24],
  ];
  // Gate discoveries belong to the explorer, like XP and flight records.
  const sealKey = "nw10.seals";
  try {
    const saved = JSON.parse(localStorage.getItem(sealKey) || "[]");
    if (Array.isArray(saved)) {
      for (const index of saved) if (Number.isInteger(index) && zones[index]) discovered.add(index);
    }
  } catch {}
  function unlock(index) {
    if (discovered.has(index)) return;
    discovered.add(index);
    try { localStorage.setItem(sealKey, JSON.stringify([...discovered])); } catch {}
  }
  let seed = 1477;
  const random = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
  const V = (...a) => new T.Vector3(...a),
    color = (v) => new T.Color(v);
  const prism = new T.OctahedronGeometry(),
    rod = new T.CylinderGeometry(0.78, 1, 1, 9),
    cube = new T.BoxGeometry();
  const dark = new T.MeshStandardMaterial({
    color: 0x696183,
    roughness: 0.66,
    metalness: 0.45,
    ...survey.cracked_concrete_wall,
  });
  const brass = new T.MeshStandardMaterial({
    color: 0xe2b269,
    metalness: 0.7,
    roughness: 0.24,
    emissive: 0x341907,
  });

  const stone = new T.MeshStandardMaterial({
    color: 0xb1adbd,
    ...survey.cobblestone_floor_03,
    roughness: 0.64,
  });
  const rock = new T.MeshStandardMaterial({
    color: 0x9289a3,
    ...survey.coast_rocks_03,
    roughness: 0.87,
    flatShading: true,
  });
  const glint = new T.MeshBasicMaterial({ color: new T.Color(3, 1.3, 0.38) });
  const haloGeometry = new T.TorusGeometry(1, 0.013, 6, 88),
    belt = new T.TorusGeometry(1, 0.048, 9, 96);
  const circle = new T.CircleGeometry(1, 72);
  const axis = new T.Object3D();
  function mesh(parent, geo, mat, x, y, z, scale = 1) {
    const item = new T.Mesh(geo, mat);
    item.position.set(x, y, z);
    item.scale.setScalar(scale);
    parent.add(item);
    return item;
  }
  // Textured crags built as irregular successive rings. The walkable
  // lip stays level while the hanging spires follow different slopes.
  function cliff(radius) {
    const vertices = [],
      uv = [],
      idx = [],
      count = 52;
    for (let row = 0; row < 7; row++)
      for (let q = 0; q <= count; q++) {
        const a = (q / count) * tau,
          sway = Math.sin(a * 3) + 0.52 * Math.cos(a * 9) + 0.33 * Math.sin(a * 17);
        const width = [1, 1.02, 0.98, 0.83, 0.56, 0.35, 0.008][row];
        const taper = [0, 0.04, 0.15, 0.35, 0.57, 0.95, 1.31][row];
        const radiusHere =
          radius * width * (1 + (row === 0 ? 0 : 0.077 * sway + 0.043 * Math.sin(a * 21 + row)));
        const height = -radius * taper * (1 + 0.13 * sway);
        vertices.push(Math.cos(a) * radiusHere, height, Math.sin(a) * radiusHere);
        uv.push((q / count) * 6, 2 * taper);
        const base = vertices.length / 3 - 1;
        if (q && row)
          idx.push(base - count - 2, base, base - 1, base - count - 2, base - count - 1, base);
      }
    const geo = new T.BufferGeometry();
    geo.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
    geo.setAttribute("uv", new T.Float32BufferAttribute(uv, 2));
    geo.setIndex(idx);
    geo.computeVertexNormals();
    return geo;
  }
  function portal(tint) {
    return new T.ShaderMaterial({
      side: T.DoubleSide,
      transparent: true,
      depthWrite: false,
      uniforms: { epoch: clock, tint: { value: color(tint) } },
      vertexShader:
        "varying vec2 pos;void main(){pos=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}",
      fragmentShader: `varying vec2 pos;uniform float epoch;uniform vec3 tint;
       void main(){
         float r=length(pos),theta=atan(pos.y,pos.x+.0001);
         float rift=theta*5.+epoch*1.7-13.*log(.25+r);
         float fog=sin(rift+cos(r*27.-epoch))*sin(r*39.-epoch*3.+theta*3.);
         float sparks=pow(max(0.,sin(49.*theta+epoch*3.+sin(17.*r))),16.);
         float rim=pow(r,5.)*(1.4+fog*.54+sparks*1.1);
         float wave=pow(max(0.,cos(rift+2.*fog)),8.);
         vec3 c=tint*(.15+rim*2.+.39*wave+.1*fog)+vec3(.09,.025,.23)*(1.1+fog);
         gl_FragColor=vec4(c,(.73+.27*r)*smoothstep(0.,.054,1.-r));
         #include <tonemapping_fragment>
         #include <colorspace_fragment>
       }`,
    });
  }
  for (const [index, [x, y, z, radius, tint, name, yaw]] of zones.entries()) {
    const island = new T.Group();
    world.add(island);
    island.position.set(x, y, z);
    island.rotation.y = yaw;
    island.name = name;
    islands.push(island);
    const shine = color(tint).multiplyScalar(3.1),
      crown = new T.MeshBasicMaterial({ color: shine });
    const packs = new Map();
    function place(geo, mat, px, py, pz, w, h, d, rz = 0, ry = 0, rx = 0) {
      let types = packs.get(geo);
      if (!types) packs.set(geo, (types = new Map()));
      let parts = types.get(mat);
      if (!parts) types.set(mat, (parts = []));
      axis.position.set(px, py, pz);
      axis.rotation.set(rx, ry, rz);
      axis.scale.set(w, h, d);
      axis.updateMatrix();
      parts.push(axis.matrix.clone());
    }
    mesh(island, cliff(radius), rock, 0, -0.19, 0);
    const disc = circle
      .clone()
      .scale(radius, radius, 1)
      .rotateX(-Math.PI / 2);
    const u = disc.attributes.uv;
    for (let k = 0; k < u.count; k++) u.setXY(k, u.getX(k) * 9, u.getY(k) * 9);
    mesh(island, disc, stone, 0, 0, 0).receiveShadow = true;
    const gate = new T.Group();
    gate.position.set(0, 7, 0);
    island.add(gate);
    rings.push(gate);
    mesh(gate, belt, brass, 0, 0, 0, 7.4);
    mesh(gate, haloGeometry, crown, 0, 0, 0.03, 6.94);
    mesh(gate, haloGeometry, crown, 0, 0, -0.04, 8.35);
    mesh(gate, circle, portal(tint), 0, 0, 0, 7);
    for (let j = 0; j < 4; j++) {
      const ring = mesh(
        island,
        haloGeometry,
        j % 2 ? brass : crown,
        0,
        -0.24 - j * 1.21,
        0,
        radius * (1.013 - 0.008 * j),
      );
      ring.rotation.x = -Math.PI / 2;
      ring.scale.z = 0.12;
    }
    for (let j = 0; j < 72; j++) {
      const a = (tau * j) / 72,
        dx = Math.cos(a),
        dz = Math.sin(a);
      place(
        cube,
        j % 3 === 0 ? glint : brass,
        dx * 7.92,
        7 + dz * 7.92,
        0,
        j % 3 === 0 ? 0.72 : 0.25,
        0.103,
        0.27,
        a,
      );
      if (j % 6 === 0) place(prism, crown, dx * 8.54, 7 + dz * 8.54, 0, 0.84, 0.285, 0.35, a);
      if (j % 2 === 0) {
        const h = radius * (0.14 + random() * 0.44);
        place(
          prism,
          dark,
          dx * radius * 0.78,
          -h * 0.55 - 2,
          dz * radius * 0.78,
          2 + random() * 3,
          h,
          2.8,
          dx * 0.32,
          a,
        );
        place(
          prism,
          j % 6 === 0 ? crown : brass,
          dx * radius * 0.78,
          -h * 1.43 - 2,
          dz * radius * 0.78,
          0.31,
          h * 0.31,
          0.34,
          dx * 0.32,
          a,
        );
      }
      if (j % 3 === 0) {
        place(prism, brass, dx * 11, 0.018, dz * 11, 1.05, 0.035, 0.23, 0, -a);
        place(cube, crown, dx * 13, 0.023, dz * 13, 0.66, 0.028, 0.065, 0, -a);
      }
    }
    for (let j = 0; j < 16; j++) {
      const a = (tau * j) / 16,
        px = radius * 0.83 * Math.cos(a),
        pz = radius * 0.83 * Math.sin(a);
      if (Math.abs(px) < 4.5) continue;
      const height = 4.4 + random() * 6 + (j % 4 === 0 ? 6 : 0) + (index % 3);
      place(rod, dark, px, height / 2, pz, 0.91, height, 0.91);
      for (const k of [0.1, 0.18, 0.84, 0.92, 1])
        place(rod, brass, px, k * height, pz, 1.02, 0.23, 1.02);
      place(rod, crown, px, height * 0.89, pz, 0.87, 0.43, 0.87);
      place(prism, crown, px, height + 2, pz, 0.61, 1.79, 0.61);
      for (let k = 0; k < 7; k++) {
        const b = random() * tau,
          h = 0.68 + random() * 1.63;
        place(
          prism,
          k % 3 ? dark : crown,
          px + Math.sin(b) * 1.7,
          0.44,
          pz + Math.cos(b) * 1.7,
          0.36,
          h,
          0.39,
          Math.sin(b) * 0.53,
        );
      }
    }
    // Different landmarks frame the approach to each gate.
    if (index === 1 || index === 4) {
      const bloom = new T.MeshStandardMaterial({
        color: tint,
        emissive: tint,
        emissiveIntensity: 0.5,
        roughness: 0.82,
      });
      const crownGeo = new T.IcosahedronGeometry(1, 1);
      for (let side of [-1, 1]) {
        const tx = side * radius * 0.49,
          tz = index === 1 ? -7 : -4;
        place(rod, dark, tx, 4, tz, 1.31, 9, 1.23, side * 0.15);
        for (let j = 0; j < 9; j++) {
          const a = (j * tau) / 9,
            s = Math.sin(a),
            c = Math.cos(a);
          place(rod, brass, tx + s * 1.7, 8, tz + c * 1.7, 0.32, 6, 0.31, -s * 0.57, 0, c * 0.56);
          for (let k = 0; k < 8; k++) {
            place(
              crownGeo,
              bloom,
              tx + s * 4.2 + random() * 3 - 1.5,
              10 + random() * 2.3,
              tz + c * 3.6 + random() * 3 - 1.5,
              1 + random() * 2,
              1 + random(),
              1.6,
              random(),
              a,
            );
          }
          for (let k = 0; k < 4; k++)
            place(
              prism,
              crown,
              tx + s * 5 + random(),
              7 + random() * 2,
              tz + c * 4.3,
              0.035,
              random() * 2.8,
              0.04,
            );
        }
      }
    } else if (index === 2 || index === 3) {
      for (let j = 0; j < 28; j++) {
        const angle = (Math.PI * j) / 27,
          sz = 5 + Math.sin(angle * 3.3) ** 2 * 18 + random() * 4;
        const px = radius * 0.72 * Math.cos(angle),
          pz = radius * 0.75 * Math.sin(angle);
        place(
          prism,
          j % 4 === 0 ? crown : dark,
          px,
          sz * 0.33,
          pz,
          1.6,
          sz * 0.79,
          2,
          0.22 * Math.cos(angle),
          angle,
        );
        if (index === 2) place(rod, crown, px * 1.38, -21 - random() * 8, pz * 1.38, 0.09, 48, 0.07);
      }
    } else if (index === 5) {
      for (let k = 0; k < 4; k++) {
        const ring = mesh(island, haloGeometry, k % 2 ? brass : crown, 0, 12, 0, 12 + k * 2.4);
        ring.rotation.set(k * 0.52, k * 0.39, 0.45);
      }
    }
    for (const [geo, batch] of packs)
      for (const [mat, parts] of batch) {
        const group = new T.InstancedMesh(geo, mat, parts.length);
        parts.forEach((matrix, n) => group.setMatrixAt(n, matrix));
        group.receiveShadow = mat === dark;
        island.add(group);
      }
    const rng = new Float32Array(3 * (ri ? 92 : 218));
    for (let v = 0; v < rng.length; v += 3) {
      rng[v] = radius * (random() * 2 - 1);
      rng[v + 1] = random() * 20 - 5;
      rng[v + 2] = radius * (random() * 2 - 1);
    }
    const bits = new T.BufferGeometry();
    bits.setAttribute("position", new T.BufferAttribute(rng, 3));
    const stars = new T.Points(
      bits,
      new T.PointsMaterial({
        size: 0.115,
        color: shine,
        transparent: true,
        opacity: 0.78,
        depthWrite: false,
        blending: T.AdditiveBlending,
      }),
    );
    island.add(stars);
    nodes.push(stars);
  }
  // Lightweight floor checks also work for a character transitioning from
  // swinging to landing. The original skyline remains below the islands.
  const roof = i.roofHeight,
    collides = i.collides;
  function under(x, z) {
    if (active)
      for (const zone of zones) if ((x - zone[0]) ** 2 + (z - zone[2]) ** 2 <= zone[3] ** 2) return zone;
  }
  i.roofHeight = (x, z) => under(x, z)?.[1] ?? roof(x, z);
  i.collides = (x, y, z, r = 0.3) => {
    if (collides(x, y, z, r)) return true;
    const area = under(x, z);
    if (!area) return false;
    const factor = Math.hypot(x - area[0], z - area[2]) / area[3];
    return y < area[1] + r * 0.65 && y > area[1] - area[3] * (1.18 - factor);
  };
  const rim = new T.PointLight(0x33dfff, 0, 36, 2);
  world.add(rim);
  const feathers = new T.Group();
  O.rig.add(feathers);
  const fans = [];
  const inlay = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide });
  for (const side of [-1, 1]) {
    const fan = new T.Group();
    fan.position.set(side * 0.13, 1.33, 0.197);
    feathers.add(fan);
    fans.push(fan);
    const pos = [],
      colors = [],
      idx = [];
    for (let layer = 0; layer < 2; layer++)
      for (let k = 0; k < 10; k++) {
        const u = k / 9;
        const endX = (0.89 + 0.34 * Math.sin(u * 3.7) - 0.27 * u) * (1 - layer * 0.33);
        const endY = (1.16 - 1.64 * u) * (0.87 - 0.31 * layer);
        for (let s = 0; s <= 10; s++) {
          const q = s / 10,
            taper = Math.pow(Math.sin(q * Math.PI), 0.69);
          const px = 0.034 + q * endX + 0.12 * Math.sin(q * 3.14);
          const py = 0.14 - u * 0.35 + q * endY + 0.09 * Math.sin(q * 3.14 + 0.1);
          const pz = 0.023 * k + q * 0.25 + 0.09 * layer;
          for (let column = 0; column < 4; column++) {
            const h = [-0.081, -0.016, 0.057, 0.066][column] * (0.035 + taper);
            pos.push(px - h * endY * 0.58, py + h, pz + (column === 1 ? 0.036 : 0) * taper);
            const c =
              column === 3 || (k === 0 && column === 2)
                ? color(0xffcc80).multiplyScalar(2.4)
                : color([0x10264a, 0x28b8c9, 0x67ffed][column]).multiplyScalar(
                    (0.43 + q * q * 1.66) * (layer ? 0.63 : 1),
                  );
            colors.push(c.r, c.g, c.b);
            const n = pos.length / 3 - 1;
            if (s && column) idx.push(n - 5, n - 1, n, n - 5, n, n - 4);
          }
        }
      }
    const geo = new T.BufferGeometry();
    geo.setAttribute("position", new T.Float32BufferAttribute(pos, 3));
    geo.setAttribute("color", new T.Float32BufferAttribute(colors, 3));
    geo.setIndex(idx);
    mesh(fan, geo, inlay, 0, 0, 0);
  }
  mesh(feathers, haloGeometry, glint, 0, 1.894, 0.04, 0.206).rotation.x = 1.41;
  const wing9 = (dt) => {
    const open = flying || O.airborne;
    for (let n = 0; n < 2; n++) {
      const side = n ? 1 : -1,
        w = fans[n],
        angle = Math.sin(elapsed * (open ? 5 : 1.65));
      const scale = open ? 1.27 : 0.55;
      w.scale.set(side * scale, scale, scale);
      w.rotation.y = side * ((open ? -0.16 : -0.31) + angle * (open ? 0.36 : 0.036));
      w.rotation.z = side * ((open ? 0.27 : 0.03) + angle * (open ? 0.13 : 0.025));
    }
  };
  const hint = document.createElement("aside");
  hint.id = "realm9";
  hint.hidden = true;
  hint.innerHTML = "<strong></strong><small></small>";
  document.body.append(hint);
  const mapButtons = zones.map(([x, y, z, r, tint, name], index) => {
    const b = document.createElement("button");
    b.dataset.act = "waypoint";
    b.dataset.zone = String(index);
    b.className = "waypoint9";
    b.textContent = name;
    b.disabled = true;
    document.querySelector(".w3-dest>div").append(b);
    return b;
  });
  function travel(index) {
    if (!active || !discovered.has(index) || !X.mapOpen()) return;
    if (l.occupied && (Math.abs(l.speed) > 1.5 || l.exit() === false)) return;
    X.toggleMap(false);
    if (d === "pause") Xe();
    visit(index);
  }
  function refreshMap() {
    mapButtons.forEach((button, n) => {
      button.disabled = !discovered.has(n);
      button.textContent = (button.disabled ? "◇ " : "◆ ") + zones[n][5];
    });
  }
  function land() {
    flying = false;
  }
  function fly() {
    if (!active || d !== "play" || l.occupied || X.mapOpen() || J.state.inside) return;
    flying = !flying;
    if (flying) {
      Me = false;
      O.release();
      O.reset();
      if (G.y < Re(G.x, G.z) + 2.6) G.y += 1.5;
      j = 0.06;
      ut = false;
    }
    X.toast(flying ? "Крылья · лети по направлению взгляда" : "Свободное падение");
  }
  function set(on) {
    if (!on && active) land();
    active = on;
    flying = false;
    lock = 0;
    zone = -1;
    elapsed = 0;
    if (!on) {
      feathers.visible = false;
      O.reset();
    }
    document.body.classList.toggle("rift9", on);
  }
  function visit(index) {
    const [x, y, z, radius, tint, name, yaw, pitch] = zones[index];
    I(x - Math.sin(yaw) * 9, z - Math.cos(yaw) * 9, yaw, pitch);
    G.y = y + 1.68;
    O.reset();
    h.reset();
    lock = 2;
    Me = false;
    ut = false;
    zone = index;
    unlock(index);
    refreshMap();
    if (discovered.size === 6 && index === 5) X.toast("Шесть печатей · двойная сила магии");
    else if (index !== 0 || elapsed > 2)
      X.toast(name + "  ·  " + discovered.size + " / " + zones.length);
  }
  function controls(input) {
    if (input.web || input.wall || l.occupied) land();
    input.aether = active && flying;
    input.tilt = j;
    input.sink = k.has("KeyZ") || k.has("ControlLeft");
  }
  function update(play, dt, moment) {
    world.visible = active || d === "title";
    veil9.value = d === "title" ? 1 : active ? 2 : 0;
    clock.value = moment;
    hint.hidden = !active || !play || l.occupied;
    feathers.visible = active && !l.occupied && !Me;
    if (!world.visible) return;
    if (feathers.visible) wing9(dt);
    const eye = d === "title" ? t.position : G;
    let closest = Infinity,
      best = -1;
    for (const [n, [x, y, z]] of zones.entries()) {
      const dist = Math.hypot(x - eye.x, y - eye.y, z - eye.z);
      if (dist < closest) {
        closest = dist;
        best = n;
      }
      islands[n].visible = dist < (ri ? 458 : 690);
      rings[n].rotation.z = moment * (0.035 + n * 0.003);
      nodes[n].position.y = Math.sin(moment * 0.96 + n);
      nodes[n].rotation.y = moment * 0.051;
    }
    const [x, y, z, radius, tint, name] = zones[best];
    rim.position.set(x, y + 6, z);
    rim.color.setHex(tint);
    rim.intensity = closest < 60 ? 525 : 0;
    if (!active || !play || l.occupied) return;
    elapsed += dt;
    lock = Math.max(0, lock - dt);
    const near = closest < radius + 6;
    if (near && Math.abs(G.y - y) < 14 && !discovered.has(best)) {
      unlock(best);
      refreshMap();
      X.toast(
        discovered.size === zones.length
          ? "Все печати пробуждены · сила заклинаний удвоена"
          : name + " · печать пробуждена",
      );
    }
    if (!lock && Math.abs(G.y - y - 6) < 6.5 && Math.hypot(G.x - x, G.z - z) < 2.8) {
      visit((best + 1) % zones.length);
      return;
    }
    zone = near ? best : -1;
    const hud = hint.children;
    hud[0].textContent = "ПЕЧАТИ   " + discovered.size + " / 6  ·  " + name;
    hud[1].textContent = near
      ? elapsed < 8
        ? ri
          ? "Взлёт или проход через врата"
          : "V · взлёт　 S · войти во врата"
        : "Врата  →  " + zones[(best + 1) % zones.length][5]
      : Math.round(closest) + " м до врат" + (flying ? "   ·   Полёт" : "");
  }
  return {
    update,
    controls,
    set,
    visit,
    fly,
    land,
    travel,
    zones,unlocked:index=>discovered.has(index),
    get active() {
      return active;
    },
    get flying() {
      return flying;
    },
    get bonus() {
      return discovered.size === 6 ? 2 : 1;
    },
    stats: () => ({ active, flying, islands: zones.length, region: zone, found: discovered.size }),
  };
})();
