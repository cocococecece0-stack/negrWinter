// Spells use the existing aim ray, damage, shield and drone logic.
// Every transient geometry belongs to this small reversible effects list.
const spells = [];
let rewind = 0;
const gold9 = new T.MeshBasicMaterial({ color: new T.Color(5.3, 1.32, 0.15) });
const cyan9 = new T.MeshBasicMaterial({ color: new T.Color(0.2, 3.8, 4.4) });
const corona = new T.TorusGeometry(1, 0.018, 6, 72);
const shard = new T.IcosahedronGeometry(1, 1);
const cast9 = document.createElement("button");
cast9.id = "fly9";
cast9.ariaLabel = "Взлететь или сложить крылья";
cast9.innerHTML =
  '<svg viewBox="0 0 32 25" width="31" height="23" fill="currentColor"><path d="M15 21Q13 5 1 2Q3 8 7 10L3 9Q6 15 11 16L7 15L15 23ZM17 21Q19 5 31 2Q29 8 25 10L29 9Q26 15 21 16L25 15L17 23Z"/></svg><span>Взлёт</span>';
cast9.onclick = realm.fly;
$8("#rack8").prepend(cast9);
const chain9 = document.createElement("div");
chain9.id = "chain9";
hud.append(chain9);
function effect(mesh, seconds, advance, own = false) {
  root.add(mesh);
  spells.push({ mesh, seconds, remaining: seconds, advance, own });
}
function wipeSpells() {
  for (const fx of spells) {
    root.remove(fx.mesh);
    if (fx.own) fx.mesh.geometry.dispose();
  }
  spells.length = 0;
}
function ringAt(position, radius, material, duration, vertical = false) {
  const loop = new T.Mesh(corona, material);
  loop.position.copy(position);
  if (vertical) loop.quaternion.copy(camera.quaternion);
  else loop.rotation.x = -Math.PI * 0.5;
  effect(loop, duration, (t) => {
    loop.scale.setScalar(Math.max(0.07, radius * Math.pow(t, 0.48)));
    loop.scale.z = radius * Math.max(0.001, 1 - t);
    if (!vertical) loop.position.y = position.y + t * 2.6;
    loop.visible = t < 0.92;
  });
}
function bolt(start, end) {
  const path = [start],
    distance = start.distanceTo(end);
  for (let j = 1; j < 25; j++) {
    const drift = Math.min(4, distance * 0.046) * Math.sin((Math.PI * j) / 25);
    path.push(
      start
        .clone()
        .lerp(end, j / 25)
        .add(v3(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(drift)),
    );
  }
  path.push(end);
  const strand = new T.CatmullRomCurve3(path);
  const lightning = new T.Mesh(new T.TubeGeometry(strand, 50, 0.097, 5, false), cyan9);
  effect(
    lightning,
    0.29,
    (p) => {
      lightning.visible = p < 0.43 || p > 0.61;
    },
    true,
  );
}
// Show the full silhouette even from a rooftop where the lower floors
// are occluded. Share the glow material across all temporary outlines.
const echo9 = new T.LineBasicMaterial({
  color: new T.Color(0.12, 2.4, 3.6),
  transparent: true,
  opacity: 0.64,
  blending: T.AdditiveBlending,
  depthWrite: false,
});
function outline9(b) {
  const pts = [];
  const edges = 18;
  const point = (j, k) => {
    const ratio = j / edges,
      fit = 1 - 0.27 * ratio * ratio;
    return v3(
      (k === 0 || k === 3 ? -1 : 1) * fit * b.width * 0.5,
      ratio * b.height,
      (k < 2 ? -1 : 1) * fit * b.depth * 0.5,
    );
  };
  for (let j = 0; j <= edges; j++)
    for (let k = 0; k < 4; k++) {
      pts.push(point(j, k), point(j, (k + 1) % 4));
      if (j < edges) pts.push(point(j, k), point(j + 1, k));
    }
  const echo = new T.LineSegments(new T.BufferGeometry().setFromPoints(pts), echo9);
  echo.position.set(b.x, b.y, b.z);
  effect(
    echo,
    2.84,
    (p) => {
      const spread = 1 + 0.23 * (1 - p) ** 4;
      echo.scale.set(spread, 1, spread);
      echo9.opacity = 0.43 + 0.23 * Math.sin(13 * p);
    },
    true,
  );
}
let preserveWave9 = true;
function rebuild(keepWave = true) {
  preserveWave9 = keepWave;
  if (rewind) return;
  if (!ruins.length) {
    restore(keepWave);
    X.toast("Город восстановлен");
    return;
  }
  stop();
  cd = 2.9;
  rewind = 2.85;
  rumble(true);
  for (const p of projectiles) root.remove(p.mesh);
  projectiles.length = 0;
  wipeSpells();
  for (const event of ruins) {
    const b = event.block;
    outline9(b);
    event.batches[1].material = glass;
    for (const batch of event.batches) batch.frustumCulled = false;
    ringAt(v3(b.x, b.y + 0.4, b.z), Math.max(b.width, b.depth) * 0.92, cyan9, 2.6);
    for (const entry of event.parts) {
      const matrix = new T.Matrix4();
      entry.batch.getMatrixAt(entry.id, matrix);
      entry.from = v3();
      entry.q = new T.Quaternion();
      entry.scale = v3();
      matrix.decompose(entry.from, entry.q, entry.scale);
    }
    const loop = new T.Mesh(corona, cyan9);
    loop.position.set(b.x, b.y, b.z);
    loop.rotation.x = -Math.PI / 2;
    loop.scale.set(b.width * 0.89, b.depth * 0.89, 6);
    effect(loop, 2.8, (p) => {
      loop.position.y = b.y + p * b.height;
      loop.scale.z = 4 + 5 * Math.sin(Math.PI * p);
    });
  }
  X.toast("Обратный ход · сборка города");
}
const rest9 = new T.Quaternion();
function rewindStep(dt) {
  rewind = Math.max(0, rewind - dt);
  const progress = 1 - rewind / 2.85;
  for (const event of ruins) {
    const { block, dummy, batches } = event;
    for (const entry of event.parts) {
      const local = (entry.origin.y - block.y) / block.height;
      const f = clamp((progress - local * 0.46) / 0.5, 0, 1);
      const shift = f * f * (3 - 2 * f),
        lift = Math.sin(shift * Math.PI);
      dummy.position.lerpVectors(entry.from, entry.origin, shift);
      dummy.position.y += lift * (7 + local * 9);
      dummy.position.x += lift * (entry.origin.z - block.z) * 0.32;
      dummy.position.z -= lift * (entry.origin.x - block.x) * 0.32;
      dummy.quaternion.slerpQuaternions(entry.q, rest9, shift);
      dummy.scale.lerpVectors(entry.scale, entry.size, shift);
      dummy.updateMatrix();
      entry.batch.setMatrixAt(entry.id, dummy.matrix);
      entry.batch.setColorAt(
        entry.id,
        new T.Color(0.32 + lift * 0.4, 0.47 + lift * 1.64, 0.6 + lift * 2.1),
      );
    }
    for (const batch of batches) {
      batch.instanceMatrix.needsUpdate = true;
      if (batch.instanceColor) batch.instanceColor.needsUpdate = true;
    }
  }
  if (rewind <= 0) {
    restore(preserveWave9);
    X.toast("Время восстановлено");
    rumble(true);
  }
}
function spellsStep(dt) {
  for (let n = spells.length - 1; n >= 0; n--) {
    const fx = spells[n];
    fx.remaining -= dt;
    fx.advance(Math.min(1, 1 - fx.remaining / fx.seconds));
    if (fx.remaining <= 0) {
      root.remove(fx.mesh);
      if (fx.own) fx.mesh.geometry.dispose();
      spells.splice(n, 1);
    }
  }
  if (rewind) rewindStep(dt);
  else settle(dt);
}
function spell(hit) {
  const launch = G.clone().addScaledVector(forward, 0.95).addScaledVector(right, 0.25);
  if (weapon === 3) {
    if (ruins.length || hp.size) {
      rebuild();
      return;
    }
    cd = 0.4;
    X.toast("Город цел · сначала призови метеор");
    return;
  }
  if (weapon === 4) {
    cd = 1.35;
    rumble(false);
    const targets = drones
      .filter((bot) => bot.mesh.position.distanceTo(G) < 135)
      .sort((a, b) => a.mesh.position.distanceTo(hit.pt) - b.mesh.position.distanceTo(hit.pt))
      .slice(0, 3);
    let from = launch;
    for (const bot of targets) {
      const point = bot.mesh.position.clone();
      bolt(from, point);
      from = point;
      impact(point, { drone: bot }, 4);
    }
    if (!targets.length) {
      bolt(launch, hit.pt);
      impact(hit.pt, hit, 4);
    }
    ringAt(from, 5, cyan9, 0.44, true);
    return;
  }
  cd = 2.4;
  rumble(true);
  const focus = hit.pt.clone(),
    station = focus.clone().add(v3(25, 121, -36));
  const meteor = new T.Mesh(shard, gold9);
  meteor.position.copy(station);
  meteor.scale.setScalar(2.1);
  ringAt(launch, 1.07, gold9, 0.34, true);
  ringAt(focus, 8, gold9, 0.93);
  ringAt(station, 18, gold9, 0.83);
  let nextTrail = 0;
  effect(meteor, 1.04, (p) => {
    meteor.position.lerpVectors(station, focus, p * p);
    meteor.rotation.set(p * 7, p * 5, p * 2);
    if (p > nextTrail) {
      dust(meteor.position, 8, 0.54, true);
      dust(meteor.position, 6, 1.1);
      nextTrail = p + 0.013;
    }
    if (p === 1) {
      ringAt(focus, 22, gold9, 0.93);
      ringAt(focus, 16, gold9, 0.54, true);
      impact(focus, hit, 2);
      for (let n = 0; n < 8; n++) {
        const p = focus
          .clone()
          .add(v3(Math.cos(n * 2.4) * 4, Math.sin(n * 1.3) * 3.7, Math.sin(n * 2.4) * 4));
        dust(p, 7 + Math.random() * 4, 0.65 + Math.random() * 0.46, true);
      }
      for (let k = 0; k < 15; k++) {
        const fragment = new T.Mesh(shard, k % 2 ? gold9 : metal),
          angle = k * 2.4;
        fragment.position.copy(focus);
        const speed = 9 + Math.random() * 10;
        effect(fragment, 1.2, (t) => {
          fragment.scale.setScalar((1 - t) * 0.45);
          fragment.position.set(
            focus.x + Math.cos(angle) * t * speed,
            focus.y + t * speed - 23 * t * t,
            focus.z + Math.sin(angle) * t * speed,
          );
        });
      }
    }
  });
}
