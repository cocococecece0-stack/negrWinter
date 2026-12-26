// Survey the same ground that supports the character. Only the first opening
// incurs the cost of sampling, hill shading and drawing elevation contours.
const atlas = (() => {
  const dialog = document.querySelector("#winter-ui .w2-mapview");
  const panel = dialog.querySelector(".w2-mapcard"),
    paper = panel.querySelector(".w2-paper");
  const heading = panel.querySelector("h2"),
    kicker = panel.querySelector(".w2-eyebrow");
  const old = [heading.textContent, kicker.innerHTML];
  const holder = document.createElement("div");
  holder.className = "atlas10";
  holder.hidden = true;
  holder.innerHTML = `<canvas role="img" aria-label="Карта земель и порталов. Нажмите на точку для перехода."></canvas>
 <div class="a10-legend"><span><i></i>Вы</span><span><i></i>Цель</span><span><i></i>Врата</span><span><i></i>Земли</span></div>
 <nav class="a10-actions" aria-label="Управление картой">
 <button type="button" aria-label="Отдалить" title="Отдалить">−</button>
 <button type="button" aria-label="Приблизить" title="Приблизить">+</button>
 <button type="button" aria-label="Показать игрока" title="Показать игрока"><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="7"/><path d="M12 1V6M12 18v5M1 12h5m12 0h5"/><circle cx="12" cy="12" r="1"/></svg></button>
 <button type="button" aria-label="Показать весь мир" title="Показать весь мир"><svg viewBox="0 0 24 24"><path d="M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6"/></svg></button></nav>
 <div class="a10-status" role="status"></div>`;
  paper.append(holder);
  const canvas = holder.querySelector("canvas"),
    ctx = canvas.getContext("2d");
  const controls = holder.querySelector("nav"),
    notice = holder.querySelector(".a10-status");
  const sidebar = document.createElement("div");
  sidebar.className = "a10-sidebar";
  sidebar.hidden = true;
  sidebar.innerHTML =
    '<div class="a10-quest"><span></span><strong></strong><small></small></div><div class="a10-landmarks"></div>';
  paper.after(sidebar);
  const [caption, title, sub] = sidebar.firstElementChild.children;
  const places = sidebar.lastElementChild;
  const lockOn = document.createElement("button");
  lockOn.type = "button";
  lockOn.title = "Показать цель на карте";
  lockOn.ariaLabel = lockOn.title;
  lockOn.innerHTML =
    '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="8"/><path d="M12 1V6M12 18v5M1 12h5m12 0h5M12 9l3 3-3 3-3-3Z"/></svg>';
  lockOn.onclick = () => {
    const target = saga.goal();
    if (!target) return;
    panel.scrollTop = 0;
    focus(target.x, target.z, Math.max(4, zoom));
  };
  sidebar.firstElementChild.append(lockOn);
  const size = 1080,
    limit = (x, a, b) => Math.max(a, Math.min(b, x)),
    player = () => (l.occupied ? l.position : G);
  const points = new Map();
  let on = false,
    dirty = true,
    texture,
    marks = [],
    hits = [],
    zoom = 1,
    cx = 0,
    cz = 0,
    width = 0,
    height = 0,
    step = 1,
    lastKey = "",
    timer = 0;
  const palette = ["#b2e3ff", "#ff9873", "#66ecce", "#f5d497"];
  const pos = (x, z) => [width / 2 + (x - cx) * step, height / 2 + (z - cz) * step];
  const fmt = (m) => (m < 1000 ? Math.round(m) + " м" : (m / 1000).toFixed(2).replace(".", ",") + " км");

  const actions = Array.from(controls.children);
  const coord = (e) => {
    const b = canvas.getBoundingClientRect();
    return [e.clientX - b.left, e.clientY - b.top];
  };
  function survey() {
    const w = 480,
      buf = new Float32Array(w * w);
    texture = document.createElement("canvas");
    texture.width = w;
    texture.height = w;
    const paint = texture.getContext("2d"),
      image = paint.createImageData(w, w),
      pixels = image.data;
    for (let j = 0; j < w; j++)
      for (let k = 0; k < w; k++) {
        const x = ((k + 0.5) * 2 * size) / w - size,
          z = ((j + 0.5) * 2 * size) / w - size;
        buf[j * w + k] = frontier.sample(x, z);
      }
    for (let j = 0; j < w; j++)
      for (let k = 0; k < w; k++) {
        const i = j * w + k,
          h = buf[i],
          p = 4 * i;
        const left = buf[i - (k ? 1 : 0)],
          top = buf[i - (j ? w : 0)];
        const water = h < 0;
        const coast = water !== left < 0 || water !== top < 0;
        const contour =
          !water &&
          (Math.floor(h / 12) !== Math.floor(left / 12) || Math.floor(h / 12) !== Math.floor(top / 12));
        const ridge = limit((2 * h - left - top) * 2.6, -20, 27);
        const grain = 3.5 * Math.sin(9883 * Math.sin(i * 0.737));
        const value =
          grain + (water ? limit(h, -10, 0) : ridge + (contour ? 15 : 0) + Math.min(41, h * 0.39));
        // Blend the four regional tints across watersheds, with a little
        // displacement from the relief rather than an artificial square edge.
        const north = limit((w * 0.42 - j) / 135, 0, 1),
          east = limit((k - w * 0.52) / 142, 0, 1),
          south = limit((j - w * 0.57) / 134, 0, 1);
        const base = water
          ? [15, 39, 56]
          : [
              28 + east * 40 + south * 21 + north * 7,
              65 - east * 18 + north * 10,
              65 - east * 11 + north * 36 - south * 9,
            ];
        for (let c = 0; c < 3; c++) pixels[p + c] = coast ? [90, 164, 161][c] : base[c] + value;
        pixels[p + 3] = 255;
      }
    paint.putImageData(image, 0, 0);
  }
  function line(path, stroke, w = 1, dash = []) {
    ctx.beginPath();
    for (const [x, y] of path) ctx.lineTo(x, y);
    ctx.strokeStyle = stroke;
    ctx.lineWidth = w;
    ctx.setLineDash(dash);
    ctx.stroke();
    ctx.setLineDash([]);
  }
  function circle(x, y, r, fill, stroke, w = 1) {
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    if (fill) {
      ctx.fillStyle = fill;
      ctx.fill();
    }
    if (stroke) {
      ctx.lineWidth = w;
      ctx.strokeStyle = stroke;
      ctx.stroke();
    }
  }
  function text(value, x, y, ink, align = "center", font = "600 11px system-ui") {
    ctx.font = font;
    ctx.textAlign = align;
    ctx.textBaseline = "middle";
    ctx.lineJoin = "round";
    ctx.strokeStyle = "#081728f2";
    ctx.lineWidth = 3.5;
    ctx.strokeText(value, x, y);
    ctx.fillStyle = ink;
    ctx.fillText(value, x, y);
  }
  function updateScale() {
    if (!width || !height) {
      dirty = true;
      return;
    }
    step = (Math.min(width, height) * zoom) / (2 * size);
    const r = Math.max(0, size - width / (2 * step)),
      s = Math.max(0, size - height / (2 * step));
    cx = limit(cx, -r, r);
    cz = limit(cz, -s, s);
    dirty = true;
    actions[0].disabled = zoom <= 1;
    actions[1].disabled = zoom >= 9;
  }
  function changeZoom(next, x = width / 2, y = height / 2) {
    const prev = step;
    zoom = limit(next, 1, 9);
    const ratio = 1 / prev - (2 * size) / Math.min(width, height) / zoom;
    cx += (x - width / 2) * ratio;
    cz += (y - height / 2) * ratio;
    updateScale();
  }
  function focus(x, z, scale) {
    zoom = scale;
    cx = x;
    cz = z;
    updateScale();
  }
  const jump = [
    () => changeZoom(zoom / 1.6),
    () => changeZoom(zoom * 1.6),
    () => focus(player().x, player().z, Math.max(zoom, 3.6)),
    () => focus(0, 0, 1),
  ];
  // The game's touch delegate consumes taps on buttons with data-act.
  // The atlas handles its own gestures, leaving the original menu intact.
  for (const container of [holder, sidebar])
    for (const key of [
      "touchstart",
      "touchmove",
      "touchend",
      "touchcancel",
      "pointerdown",
      "pointermove",
      "pointerup",
      "pointercancel",
      "click",
    ])
      container.addEventListener(key, (e) => e.stopPropagation());
  actions.forEach((button, i) => (button.onclick = jump[i]));
  function status(message) {
    clearTimeout(timer);
    notice.textContent = message;
    timer = setTimeout(() => {
      notice.textContent = "";
    }, 3200);
  }
  function visit(pin) {
    if (!X.mapOpen() || !realm.active) return;
    if (pin.kind === "gate" && !realm.unlocked(pin.id)) {
      status(pin.name + " · сначала долети до врат");
      return;
    }
    if (l.occupied && Math.abs(l.speed) > 1.5) {
      status("Останови автомобиль");
      return;
    }
    if (pin.kind === "gate") realm.travel(pin.id);
    else if (pin.kind === "land") travelFar(pin.id);
    else if (pin.kind === "city") panel.querySelector('[data-act="travel-' + pin.id + '"]')?.click();
    if (X.mapOpen()) status(pin.name);
  }
  function open() {
    marks = frontier.sites.map(([name, x, y, z], id) => ({
      name,
      x,
      z,
      id,
      kind: "land",
      ink: palette[id],
    }));
    places.replaceChildren();
    for (const pin of marks) {
      const button = document.createElement("button");
      button.type = "button";
      button.dataset.far = pin.id;
      button.style.setProperty("--pin", pin.ink);
      button.innerHTML = "<i></i><span></span><small></small>";
      button.querySelector("span").textContent = pin.name;
      button.querySelector("small").textContent = fmt(
        Math.hypot(player().x - pin.x, player().z - pin.z),
      );
      button.onclick = () => visit(pin);
      places.append(button);
    }
    realm.zones.forEach(([x, y, z, r, tint, name], id) =>
      marks.push({ name, x, z, id, kind: "gate", ink: "#" + tint.toString(16).padStart(6, "0") }),
    );
    for (const o of ns)
      marks.push({ name: o.name, x: o.x, z: o.z, id: o.id, kind: "city", ink: "#dccfb0" });
    marks.push(
      ...[
        ["coast", "Скалы у пирса", -318, 121.5],
        ["mirror", "Зеркало", D1.x, D1.z],
        ["gallery", "Аркада", v1.x, v1.z],
        ["sauna", "Баня", E1.x, E1.z],
      ].map(([id, name, x, z]) => ({ id, name, x, z, ink: "#dccfb0", kind: "city" })),
    );
    panel.scrollTop = 0;
    focus(0, 0, 1);
    if (!texture) survey();
  }
  // Every label is tested against both landmarks and existing labels, keeping
  // the downtown cluster legible when zoomed in on a narrow phone.
  function draw(goal) {
    const px = Math.min(2.5, devicePixelRatio || 1);
    if (canvas.width !== Math.round(width * px) || canvas.height !== Math.round(height * px)) {
      canvas.width = Math.round(width * px);
      canvas.height = Math.round(height * px);
    }
    ctx.setTransform(px, 0, 0, px, 0, 0);
    ctx.fillStyle = "#091a28";
    ctx.fillRect(0, 0, width, height);
    // Continue the graticule under the margin in wide and landscape views.
    for (let a = (width / 2) % 29; a < width; a += 29)
      line(
        [
          [a, 0],
          [a, height],
        ],
        "#749daf13",
      );
    for (let b = (height / 2) % 29; b < height; b += 29)
      line(
        [
          [0, b],
          [width, b],
        ],
        "#749daf13",
      );
    const bearing = height * 0.43;
    circle(width / 2, height / 2, bearing * 1.7, null, "#9ce7e324");
    circle(width / 2, height / 2, bearing * 1.76, null, "#9ce7e31c");
    for (let j = 0; j < 72; j++) {
      const a = (Math.PI * j) / 36;
      const pointer = (radius) => [
        width / 2 + bearing * radius * Math.sin(a),
        height / 2 + bearing * radius * Math.cos(a),
      ];
      line([pointer(1.7), pointer(j % 3 ? 1.73 : 1.8)], "#9ce7e324");
    }
    const [ox, oy] = pos(-size, -size),
      span = step * size * 2;
    ctx.drawImage(texture, ox, oy, span, span);
    ctx.strokeStyle = "#84cdcf69";
    ctx.lineWidth = 1;
    ctx.strokeRect(ox + 0.5, oy + 0.5, span - 1, span - 1);
    for (let j = -1000; j <= 1000; j += zoom > 3 ? 50 : 200) {
      line([pos(-size, j), pos(size, j)], "#94ded91a");
      line([pos(j, -size), pos(j, size)], "#94ded91a");
    }
    for (const road of Lb)
      line(
        road.map((p) => pos(...p)),
        "#d7bc8b86",
        Math.min(2, 0.55 + zoom * 0.22),
      );
    for (let j = 120; j <= 370; j += 50) line([pos(j, 230), pos(j, 380)], "#e6d3a893", 0.8);
    for (let j = 230; j <= 380; j += 50) line([pos(120, j), pos(370, j)], "#e6d3a893", 0.8);
    const frost = ctx.createRadialGradient(
      width / 2,
      height / 2,
      0.15 * span,
      width / 2,
      height / 2,
      span * 0.72,
    );
    frost.addColorStop(0, "#06162706");
    frost.addColorStop(1, "#05121c73");
    ctx.fillStyle = frost;
    ctx.fillRect(0, 0, width, height);
    const gates = marks.filter((o) => o.kind === "gate");
    line(
      [...gates, gates[0]].map((o) => pos(o.x, o.z)),
      "#8dffed80",
      1,
      [3, 4],
    );
    const me = player(),
      [mx, my] = pos(me.x, me.z);
    const heading = l.occupied ? l.yaw : Ee;
    let occupied = [
      [0, 0, 44, 52],
      [0, height - 31, 88, height],
      [mx - 13, my - 13, mx + 13, my + 13],
    ];
    hits = [];
    if (goal) {
      const [gx, gz] = pos(goal.x, goal.z);
      line(
        [
          [mx, my],
          [gx, gz],
        ],
        "#ffd789cf",
        1.7,
        [6, 4],
      );
      occupied.push([gx - 16, gz - 16, gx + 16, gz + 16]);
    }
    for (const pin of marks) {
      if (pin.kind === "city" && zoom < 2.3) continue;
      const [x, y] = pos(pin.x, pin.z);
      if (x < -10 || y < -10 || x > width + 10 || y > height + 10) continue;
      const gate = pin.kind === "gate",
        land = pin.kind === "land";
      const unlocked = !gate || realm.unlocked(pin.id);
      const radius = land ? 10 : gate ? 7 : 4;
      hits.push({ x, y, pin, radius });
      occupied.push([x - radius - 3, y - radius - 3, x + radius + 3, y + radius + 3]);
      const ink = unlocked ? pin.ink : "#94abb4";
      if (land) {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(Math.PI / 4);
        ctx.fillStyle = "#0c2431";
        ctx.strokeStyle = ink;
        ctx.lineWidth = 1.4;
        ctx.fillRect(-7, -7, 14, 14);
        ctx.strokeRect(-7, -7, 14, 14);
        ctx.fillStyle = ink;
        ctx.fillRect(-3, -3, 6, 6);
        ctx.restore();
      } else {
        circle(x, y, radius, "#0d2434", ink, 1.6);
        if (unlocked) circle(x, y, gate ? 3 : 1.6, ink);
        else
          line(
            [
              [x - 2.4, y],
              [x + 2.4, y],
            ],
            ink,
          );
      }
    }
    const small = Math.min(width, height) < 440;
    for (const item of hits) {
      const { pin, x, y, radius } = item;
      if (pin.kind === "city" && zoom < 3.4) continue;
      if (pin.kind === "gate" && zoom < 1.4 && small) continue;
      ctx.font = (small ? "600 10.5px" : "600 12px") + " system-ui";
      const w = ctx.measureText(pin.name).width / 2 + 4;
      const margin = goal && Math.hypot(pin.x - goal.x, pin.z - goal.z) * step < 18 ? 20 : radius;
      for (const [ax, ay] of [
        [x, y + margin + 11],
        [x, y - margin - 11],
        [x + w + margin + 4, y],
        [x - w - margin - 4, y],
        [x, y + margin + 21],
        [x, y - margin - 21],
      ]) {
        const mid = limit(ax, w + 3, width - w - 3),
          rect = [mid - w, ay - 8, mid + w, ay + 8];
        if (
          rect[1] < 1 ||
          rect[3] > height - 1 ||
          occupied.some(([a, b, c, d]) => a < rect[2] && b < rect[3] && c > rect[0] && d > rect[1])
        )
          continue;
        text(pin.name, mid, ay, pin.kind === "land" ? "#fff2d4" : "#daecee", "center", ctx.font);
        occupied.push(rect);
        item.rect = rect;
        break;
      }
    }
    if (goal) {
      const [gx, gz] = pos(goal.x, goal.z);
      const near = Math.hypot(gx - mx, gz - my);
      if (near < 34 && near >= 4) circle(gx, gz, 3, "#ffdb98", "#4b3827", 1);
      circle(gx, gz, 15, "#ffb94e25", "#ffd280", 1.6);
      for (let k = 0; k < 4; k++) {
        const a = (Math.PI * k) / 2;
        line(
          [
            [gx + Math.cos(a) * 10, gz + Math.sin(a) * 10],
            [gx + Math.cos(a) * 19, gz + Math.sin(a) * 19],
          ],
          "#ffe0a5",
          1.6,
        );
      }
    }
    ctx.save();
    ctx.translate(mx, my);
    ctx.rotate(-heading);
    const close = goal && Math.hypot(me.x - goal.x, me.z - goal.z) * step < 32;
    if (close) ctx.scale(0.73, 0.73);
    circle(0, 0, 12, "#132638df", "#70fff3", 1);
    ctx.beginPath();
    ctx.moveTo(0, -9);
    ctx.lineTo(6, 7);
    ctx.lineTo(0, 4);
    ctx.lineTo(-6, 7);
    ctx.closePath();
    ctx.fillStyle = "#8cffec";
    ctx.fill();
    ctx.restore();
    text("С", 20, 14, "#ffdda0");
    line(
      [
        [14, 36],
        [20, 24],
        [26, 36],
        [20, 33],
        [14, 36],
      ],
      "#ffe7b5",
      1.6,
    );
    const meters = [500, 200, 100, 50, 25].find((m) => m * step < 82) || 25;
    const bar = meters * step;
    line(
      [
        [11, height - 12],
        [11, height - 8],
        [11 + bar, height - 8],
        [11 + bar, height - 12],
      ],
      "#bdd5de",
      1.4,
    );
    text(meters + " м", 12, height - 20, "#bdd5de", "left", "500 10px system-ui");
    lockOn.hidden = !goal;
    caption.textContent = goal
      ? "ЦЕЛЬ  /  " + fmt(Math.hypot(goal.x - me.x, goal.z - me.z))
      : "ОТКРЫТЫЙ МИР";
    title.textContent = goal?.name || "Архипелаг разломов";
    sub.textContent =
      "Врата  " +
      gates.filter((g) => realm.unlocked(g.id)).length +
      " / " +
      gates.length +
      "   ·   Высота  " +
      Math.round(me.y) +
      " м";
  }
  function nearest(x, y) {
    let best = null,
      dist = 18;
    for (const { x: a, y: b, pin, rect } of hits) {
      if (rect && x >= rect[0] && x <= rect[2] && y >= rect[1] && y <= rect[3]) return pin;
      const r = Math.hypot(a - x, b - y);
      if (r < dist) {
        best = pin;
        dist = r;
      }
    }
    return best;
  }
  let down = null;
  canvas.addEventListener("pointerdown", (e) => {
    if (e.button !== 0) return;
    canvas.setPointerCapture(e.pointerId);
    const p = coord(e);
    points.set(e.pointerId, p);
    down = points.size === 1 ? p : null;
  });
  canvas.addEventListener("pointermove", (e) => {
    const [x, y] = coord(e),
      prev = points.get(e.pointerId);
    if (!prev) {
      canvas.style.cursor = nearest(x, y) ? "pointer" : "grab";
      return;
    }
    canvas.style.cursor = "grabbing";
    const other = Array.from(points.entries()).find(([id]) => id !== e.pointerId)?.[1];
    if (other) {
      const ratio =
        Math.hypot(x - other[0], y - other[1]) /
        Math.max(1, Math.hypot(prev[0] - other[0], prev[1] - other[1]));
      changeZoom(zoom * ratio, other[0], other[1]);
    } else {
      if (down && Math.hypot(x - down[0], y - down[1]) >= 6) down = null;
      cx -= (x - prev[0]) / step;
      cz -= (y - prev[1]) / step;
      updateScale();
    }
    points.set(e.pointerId, [x, y]);
  });
  for (const type of ["pointerup", "pointercancel", "lostpointercapture"])
    canvas.addEventListener(type, (e) => {
      if (!points.delete(e.pointerId)) return;
      const pin = down && type === "pointerup" && nearest(...coord(e));
      down = null;
      canvas.style.cursor = "grab";
      if (pin) visit(pin);
    });
  canvas.addEventListener(
    "wheel",
    (e) => {
      e.preventDefault();
      e.stopPropagation();
      changeZoom(zoom * Math.exp(-e.deltaY * 0.002), ...coord(e));
    },
    { passive: false },
  );
  function update() {
    const visible = realm.active && X.mapOpen();
    if (visible !== on) {
      on = visible;
      panel.classList.toggle("atlas-open", on);
      holder.hidden = sidebar.hidden = !on;
      heading.textContent = on ? "Мир разломов" : old[0];
      kicker.innerHTML = on ? "АТЛАС  /  LOS ANGELES" : old[1];
      points.clear();
      notice.textContent = "";
      if (on) open();
    }
    if (!on) return;
    if (width !== canvas.clientWidth || height !== canvas.clientHeight) {
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      updateScale();
    }
    if (!width || !height) return;
    const goal = saga.goal(),
      key = [goal?.x, goal?.z, goal?.name, player().x, player().z].join("|");
    if (key !== lastKey || dirty) {
      draw(goal);
      lastKey = key;
      dirty = false;
    }
  }
  return { update };
})();
