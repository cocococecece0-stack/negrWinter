// New land beyond the old 1 km terrain. The physics surface is sampled
// from the very same triangles as the visible ground, including the seams.
const frontier = (() => {
  const T = Ti,
    world = new T.Group();
  world.name = "Shores of the eclipse";
  e.add(world);
  world.visible = false;
  const sites = [
    ["Ледяной собор", -92, 74, -780, 0],
    ["Кузня титанов", 812, 47, -110, -Math.PI / 2],
    ["Сад левиафана", -806, 21, 164, Math.PI / 2],
    ["Око рассвета", 112, 56, 825, Math.PI],
  ];
  const PI = Math.PI,
    circle = 2 * PI;
  const { sin, cos, hypot, abs, min, max, floor } = Math;
  const clamp = (v) => min(1, max(0, v));
  function smooth(a, b, x) {
    const u = clamp((x - a) / (b - a));
    return u * u * (3 - 2 * u);
  }
  const mix = (a, b, t) => a + (b - a) * t;
  const extent = (x, z) => max(abs(x), abs(z));
  const outside = (x, z) => realm.active && extent(x, z) > 395;
  let seed = 34035;
  const random = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
  function hash(a, b) {
    const s = Math.imul(a, 374761393) + Math.imul(b, 668265263);
    const h = Math.imul(s ^ (s >>> 13), 1274126177);
    return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
  }
  function noise(x, z) {
    const x0 = floor(x),
      z0 = floor(z),
      u = smooth(0, 1, x - x0),
      v = smooth(0, 1, z - z0);
    return mix(
      mix(hash(x0, z0), hash(x0 + 1, z0), u),
      mix(hash(x0, z0 + 1), hash(x0 + 1, z0 + 1), u),
      v,
    );
  }
  // Preserve skyline silhouettes outside the new playable area. Both
  // mountain shells from the old backdrop were inside the new boundary.
  const shells = n.group.children.filter(
    (m) =>
      m.geometry?.attributes?.color &&
      !m.geometry.attributes.uv &&
      !m.isInstancedMesh &&
      m.material?.onBeforeCompile?.toString().includes("mountainP"),
  );
  const islands = [
    [-804, 160, 139, 126, 61],
    [-692, -86, 76, 105, 81],
    [-917, -198, 119, 66, 49],
    [-528, 384, 86, 94, 79],
    [-720, 547, 101, 71, 86],
    [-957, 490, 87, 92, 63],
    [-578, -498, 107, 80, 53],
    [-956, 838, 165, 192, 129],
    [-585, 857, 108, 157, 72],
    [-769, -868, 162, 204, 104],
    [-1067, -572, 90, 159, 88],
  ];
  const innerGround = n.ground;
  const limit = 1250,
    span = 250,
    step = 6.25,
    cols = 401;
  const heights = new Float32Array(cols * cols);
  let baked = false;
  function urban(x, z) {
    const east = max(399 - x, x - 977, -z, z - 625);
    const south = max(-94 - x, x - 655, 397 - z, z - 835);
    return 1 - smooth(-6, 58, min(east, south));
  }
  function sculpt(x, z) {
    const radial = extent(x, z);
    if (radial <= 500) return innerGround(x, z);
    const broad = noise(x * 0.0037 + 4, z * 0.0038);
    const mid = noise(x * 0.0122 - 2, z * 0.0126 + 19);
    const fine = noise(x * 0.052, z * 0.043 + 14);
    const ridge = 1 - abs(2 * noise(x * 0.006 + mid * 0.42, z * 0.0058) - 1);
    const north = smooth(300, 855, -z);
    const coast = 1 - smooth(-462, -229, x + 48 * sin(z * 0.008) + 47 * (mid - 0.5));
    const shore = 9 + 26 * broad + 12 * mid + 2.5 * fine;
    const crest = (93 + 83 * north) * (ridge * 0.6 + 0.18 + 0.22 * mid) * (0.31 + 0.69 * broad);
    let y = shore + crest * (0.22 + 0.78 * smooth(0.36, 0.82, broad)) + north * (mid - 0.55) * 27;
    y = mix(y, 2.02 + 0.22 * fine, urban(x, z));
    if (coast > 0) {
      let land = -16;
      for (const [ix, iz, rx, rz, peak] of islands) {
        const dx = (x - ix) / rx,
          dz = (z - iz) / rz;
        if (abs(dx) > 1.4 || abs(dz) > 1.4) continue;
        const degree = 1 - Math.sqrt(dx * dx + dz * dz) + 0.36 * (mid - 0.53) + 0.12 * (fine - 0.5);
        land = max(land, degree * peak * (0.68 + 0.52 * ridge) - 3.1);
      }
      y = mix(y, land, coast);
    }
    // Sheltered clearings, with generous level space for portals and combat.
    for (const [, sx, h, sz, yaw] of sites) {
      const d2 = (x - sx + sin(yaw) * 27) ** 2 + (z - sz + cos(yaw) * 27) ** 2;
      if (d2 < 165 ** 2) y = mix(h, y, smooth(63, 165, Math.sqrt(d2)));
    }
    // Leave room above the ice race and its flight path, even where a
    // procedural ridge would otherwise rise through the last checkpoint.
    const corridor = max(-130 - x, x - 82, -975 - z, z + 817);
    if (corridor < 55) y = mix(min(y, 72), y, smooth(0, 55, corridor));
    if (radial < 570)
      y = mix(innerGround((x * 500) / radial, (z * 500) / radial), y, smooth(500, 570, radial));
    return y;
  }
  function bake() {
    if (baked) return;
    baked = true;
    for (let k = 0; k < cols; k++)
      for (let j = 0; j < cols; j++) {
        const x = j * step - limit,
          z = k * step - limit;
        if (extent(x, z) >= 500) heights[j + k * cols] = sculpt(x, z);
      }
  }
  function sample(x, z) {
    if (extent(x, z) < 500) return innerGround(x, z);
    bake();
    const fx = max(0, min(cols - 1, (x + limit) / step)),
      fz = max(0, min(cols - 1, (z + limit) / step));
    const j = min(cols - 2, floor(fx)),
      k = min(cols - 2, floor(fz)),
      dx = fx - j,
      dz = fz - k;
    const b = k * cols + j;
    const tl = heights[b],
      tr = heights[b + 1],
      bl = heights[b + cols],
      br = heights[b + cols + 1];
    return dx + dz < 1
      ? tl + dx * (tr - tl) + dz * (bl - tl)
      : br + (1 - dx) * (bl - br) + (1 - dz) * (tr - br);
  }
  const tileMaterial = new T.MeshStandardMaterial({
    vertexColors: true,
    roughness: 0.91,
    map: survey.cracked_concrete_wall.map,
    normalMap: survey.cracked_concrete_wall.normalMap,
    normalScale: new T.Vector2(0.33, 0.33),
  });
  tileMaterial.onBeforeCompile = (shader) => {
    shader.vertexShader =
      "varying vec3 ftWorld;\n" +
      shader.vertexShader.replace(
        "#include <begin_vertex>",
        "#include <begin_vertex>\nftWorld=position;",
      );
    shader.fragmentShader =
      "varying vec3 ftWorld;\n" +
      shader.fragmentShader.replace(
        "#include <map_fragment>",
        `
      vec3 sampleFt=texture2D(map,vMapUv).rgb;
      float rockFt=texture2D(map,vMapUv*.23+vec2(.27,.32)).g;
      float detailFt=dot(sampleFt,vec3(.42,.43,.15));
      float gritFt=(1.-smoothstep(8.,112.,length(cameraPosition-ftWorld)));
      float veinsFt=sin(ftWorld.y*3.2+.24*ftWorld.x-1.2*rockFt);
      diffuseColor.rgb*=mix(.91,clamp(.34+detailFt*2.3+rockFt*.35+.055*veinsFt,.39,1.54),.33+.67*gritFt);
    `,
      );
  };
  const tintedRock = new T.MeshStandardMaterial({ roughness: 0.84, flatShading: true });
  const box = new T.BoxGeometry(),
    spire = new T.OctahedronGeometry(),
    basalt = new T.IcosahedronGeometry(1, 0);
  const stem = new T.CylinderGeometry(0.69, 1, 1, 7);
  const fir = new T.ConeGeometry(1, 1, 7),
    torus = new T.TorusGeometry(1, 0.027, 6, 68);
  const v3 = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z);
  const col = (hex) => new T.Color(hex),
    glow = (hex, power) => col(hex).multiplyScalar(power);
  const ember = new T.MeshBasicMaterial({ color: 0xffffff });
  const forge = new T.MeshStandardMaterial({ color: 0xffffff, metalness: 0.61, roughness: 0.31 });
  const matrix = new T.Object3D();
  function batches(parent) {
    const packs = new Map();
    function add(shape, mat, c, x, y, z, sx, sy, sz, rx = 0, ry = 0, rz = 0) {
      const key = shape.id * 1e5 + mat.id;
      if (!packs.has(key)) packs.set(key, { shape, mat, rows: [] });
      matrix.position.set(x, y, z);
      matrix.scale.set(sx, sy, sz);
      matrix.rotation.set(rx, ry, rz, "YXZ");
      matrix.updateMatrix();
      packs.get(key).rows.push([matrix.matrix.clone(), c.isColor ? c : col(c)]);
    }
    function finish() {
      let total = 0;
      for (const { shape, mat, rows } of packs.values()) {
        const mesh = new T.InstancedMesh(shape, mat, rows.length);
        for (let j = 0; j < rows.length; j++) {
          mesh.setMatrixAt(j, rows[j][0]);
          mesh.setColorAt(j, rows[j][1]);
        }
        mesh.receiveShadow = mat !== ember;
        mesh.computeBoundingSphere();
        parent.add(mesh);
        total += rows.length;
      }
      packs.clear();
      return total;
    }
    return { add, finish };
  }
  const ice = col(0xd5eeff),
    rock = col(0x655a7c),
    forest = col(0x34645e),
    grass = col(0x859474),
    ash = col(0x7d4145);
  const sand = col(0xe5c898),
    street = col(0x535667),
    cliff = col(0x484359),
    golden = col(0xd89269);
  const region = (x, z) => (x < -400 ? 2 : z < -495 ? 0 : z > 655 ? 3 : 1);
  function pigment(x, z, y, c) {
    const frost = smooth(525, 795, -z),
      heat = smooth(395, 850, x) * (1 - smooth(-112, 86, z));
    const slope =
      max(abs(sample(x + 3, z) - sample(x - 3, z)), abs(sample(x, z + 3) - sample(x, z - 3))) / 6;
    const patch = noise(x * 0.038, z * 0.047);
    c.copy(forest)
      .lerp(grass, patch)
      .lerp(golden, smooth(721, 970, z) * 0.81)
      .lerp(ash, heat)
      .lerp(rock, smooth(0.16, 0.68, slope))
      .lerp(cliff, smooth(0.45, 1.06, slope))
      .lerp(ice, frost * smooth(36, 82, y + patch * 27 - 19 * slope))
      .lerp(sand, 1 - smooth(0.8, 7, y))
      .lerp(street, urban(x, z) * (1 - smooth(3, 10, y)))
      .multiplyScalar(0.76 + 0.29 * patch + 0.16 * hash(x * 17, z * 13));
  }
  const chunks = [],
    monuments = [],
    animations = [];
  let instances = 0,
    visibleTiles = 0,
    nearTiles = 0,
    built = false;
  // One heightfield with switchable triangle density. Edge strips hide
  // level-of-detail joins. Distant vegetation leaves the render list.
  function terrainChunk(x0, z0) {
    const count = 40,
      side = count + 1;
    const p = [],
      uv = [],
      rgb = [],
      c = col(0);
    function vertex(x, z, y, skirt = 0) {
      p.push(x, y - skirt, z);
      uv.push(x / 9.5 + 0.023 * y, z / 9.5 + 0.017 * y);
      pigment(x, z, y, c);
      rgb.push(c.r, c.g, c.b);
    }
    for (let k = 0; k <= count; k++)
      for (let j = 0; j <= count; j++) {
        const x = x0 + j * step,
          z = z0 + k * step;
        vertex(x, z, sample(x, z));
      }
    const edge = [];
    for (let j = 0; j < count; j++) edge.push(j);
    for (let j = 0; j < count; j++) edge.push(count + side * j);
    for (let j = 0; j < count; j++) edge.push(side * side - 1 - j);
    for (let j = 0; j < count; j++) edge.push(side * (count - j));
    for (const j of edge) {
      p.push(p[j * 3], p[j * 3 + 1] - 22, p[j * 3 + 2]);
      uv.push(uv[2 * j], uv[2 * j + 1]);
      rgb.push(rgb[3 * j], rgb[3 * j + 1], rgb[3 * j + 2]);
    }
    function topology(stride) {
      const idx = [];
      for (let k = 0; k < count; k += stride)
        for (let j = 0; j < count; j += stride) {
          const a = j + k * side,
            b = a + stride,
            c = a + side * stride,
            d = c + stride;
          idx.push(a, c, b, b, c, d);
        }
      const start = side * side;
      for (let j = 0; j < edge.length; j += stride) {
        const k = (j + stride) % edge.length;
        idx.push(edge[j], edge[k], start + j, edge[k], start + k, start + j);
      }
      return new T.Uint16BufferAttribute(idx, 1);
    }
    const geo = new T.BufferGeometry();
    geo.setAttribute("position", new T.Float32BufferAttribute(p, 3));
    geo.setAttribute("uv", new T.Float32BufferAttribute(uv, 2));
    geo.setAttribute("color", new T.Float32BufferAttribute(rgb, 3));
    const hi = topology(1),
      lo = topology(4);
    geo.setIndex(hi);
    geo.computeVertexNormals();
    geo.computeBoundingSphere();
    const mesh = new T.Mesh(geo, tileMaterial);
    mesh.receiveShadow = true;
    world.add(mesh);
    const grove = new T.Group();
    world.add(grove);
    chunks.push({ mesh, grove, hi, lo, x: x0 + span / 2, z: z0 + span / 2 });
    const { add, finish } = batches(grove);
    for (let j = 0; j < (ri ? 62 : 115); j++) {
      const x = x0 + random() * span,
        z = z0 + random() * span,
        y = sample(x, z);
      if (y < 1 || urban(x, z) > 0.25 || sites.some(([, sx, , sz]) => hypot(x - sx, z - sz) < 90))
        continue;
      const zone = region(x, z),
        h = 2.5 + random() ** 1.7 * 16;
      const a = random() * circle;
      if (j % 4 === 0 || zone === 1) {
        const l = h * (zone === 1 ? 0.88 : 0.26);
        add(
          basalt,
          tintedRock,
          zone === 0 ? 0xaebdca : 0x50485e,
          x,
          y - 0.2,
          z,
          h * 0.36,
          l,
          h * 0.27,
          0.07,
          a,
          0.21,
        );
        if (zone === 1 && j % 4 === 0)
          add(spire, ember, glow(0xff5b14, 1.8), x, y + l * 0.69, z, 0.3, l * 0.47, 0.4, 0.33, a);
      } else if (zone === 0 || zone === 3) {
        add(stem, tintedRock, 0x56434a, x, y + h * 0.22, z, 0.23, h * 0.68, 0.23);
        for (let tier = 0; tier < 3; tier++)
          add(
            fir,
            tintedRock,
            zone === 0 ? [0x233947, 0x455e70, 0xc7dfed][tier] : [0x5c3628, 0xb34a21, 0xe79331][tier],
            x,
            y + h * (0.4 + tier * 0.2),
            z,
            h * (0.26 - tier * 0.042),
            h * 0.54,
            h * (0.26 - tier * 0.042),
            0,
            a + tier,
          );
      } else {
        add(stem, tintedRock, 0x49394a, x, y + h * 0.43, z, 0.35, h, 0.34, 0.07, a);
        add(
          basalt,
          tintedRock,
          j % 3 ? 0x32736b : 0x9679a2,
          x,
          y + h * 0.86,
          z,
          h * 0.39,
          h * 0.34,
          h * 0.39,
          0,
          a,
        );
      }
    }
    instances += finish();
  }
  const solids = new Map(),
    anchors = [];
  function key(x, z) {
    return floor(x / 32) + floor(z / 32) * 100;
  }
  function solid(x, z, sx, sz, height, foundation = -3) {
    const block = { x, z, sx, sz, height, foundation };
    for (let z0 = floor((z - sz - 2) / 32); z0 <= floor((z + sz + 2) / 32); z0++)
      for (let x0 = floor((x - sx - 2) / 32); x0 <= floor((x + sx + 2) / 32); x0++) {
        const k = x0 + z0 * 100;
        if (!solids.has(k)) solids.set(k, []);
        solids.get(k).push(block);
      }
  }
  function ceiling(x, z, pad = 0, y = Infinity) {
    let high = -Infinity;
    const blocks = solids.get(key(x, z));
    if (blocks)
      for (const b of blocks)
        if (abs(x - b.x) <= b.sx + pad && abs(z - b.z) <= b.sz + pad && y + pad > b.foundation)
          high = max(high, b.height);
    return high;
  }
  // The original skyline was built from unit cube instances. Read their
  // final transforms so the new walkable skyline and roofs never drift.
  let towers = 0;
  for (const obj of i.group.children) {
    if (!obj.isInstancedMesh || obj.geometry.type !== "BoxGeometry") continue;
    const a = obj.instanceMatrix.array;
    for (let j = 0; j < obj.count; j++) {
      const k = j * 16,
        x = a[k + 12],
        y = a[k + 13] + i.group.position.y,
        z = a[k + 14],
        w = abs(a[k]),
        h = abs(a[k + 5]),
        d = abs(a[k + 10]);
      if (extent(x, z) < 400 || w < 3 || d < 3 || h < 0.2) continue;
      const top = y + h * 0.5;
      if (top < 5) continue;
      if (h > 6 && y - h * 0.5 < 4) {
        towers++;
        if (h > 19)
          for (const side of [-1, 1])
            anchors.push({
              x: x + side * (w * 0.5 + 0.22),
              y: top,
              z: z + d * 0.5 + 0.17,
              name: "Бульвар эха",
            });
      }
      solid(x, z, w * 0.5, d * 0.5, top, y - h * 0.5 > 0.8 ? y - h * 0.5 - 0.85 : -5);
    }
  }
  // Most surfaces are generated only once the player enters the rift.
  const ground = n.height,
    water = n.isWater,
    iceCheck = n.isIce,
    snow = n.snowAt;
  const blocked = n.blocked,
    wall = i.collides,
    roof = i.roofHeight;
  const land = (x, z) => realm.active && extent(x, z) > 500;
  n.height = (x, z) => (land(x, z) ? max(0.025, sample(x, z)) : ground(x, z));
  n.isWater = (x, z) => (land(x, z) ? sample(x, z) < 0 : water(x, z));
  n.isIce = (x, z) => !land(x, z) && iceCheck(x, z);
  n.snowAt = (x, z) => (land(x, z) ? z < -695 && sample(x, z) > 50 : snow(x, z));
  r.isIce = n.isIce;
  r.isWater = n.isWater;
  n.blocked = (x, z, pad = 0.38) =>
    outside(x, z)
      ? extent(x, z) > 1080 - pad || n.isWater(x, z) || ceiling(x, z, pad) > n.height(x, z) + 0.35
      : blocked(x, z, pad);
  i.collides = (x, y, z, pad = 0.3) =>
    outside(x, z) ? ceiling(x, z, pad, y) > y - pad || sample(x, z) > y + pad : wall(x, y, z, pad);
  i.roofHeight = (x, z) => {
    if (!outside(x, z)) return roof(x, z);
    const level = ceiling(x, z);
    return level > n.height(x, z) + 0.15 ? level : null;
  };
  r.roofHeight = i.roofHeight;
  function returnInside() {
    if (!realm.active) return;
    const driver = l.occupied,
      car = extent(l.position.x, l.position.z) > 393;
    if (car) l.reset();
    if (extent(G.x, G.z) > 393 || (driver && car)) I(170, 280, -1.24, -0.05);
  }

  // Each shrine is authored in local space. Negative Z is the view
  // from its landing. Merge repeated parts by material and geometry.
  const stamp = document.createElement("canvas");
  stamp.width = stamp.height = 96;
  const ctx = stamp.getContext("2d"),
    gradient = ctx.createRadialGradient(48, 48, 3, 48, 48, 48);
  gradient.addColorStop(0, "rgba(2,3,10,.97)");
  gradient.addColorStop(0.35, "rgba(2,3,10,.77)");
  gradient.addColorStop(0.75, "rgba(4,2,10,.16)");
  gradient.addColorStop(1, "rgba(0,3,10,0)");
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, 96, 96);
  const occlusion = new T.MeshBasicMaterial({
    map: new T.CanvasTexture(stamp),
    transparent: true,
    depthWrite: false,
  });
  const footprint = new T.PlaneGeometry(1, 1).rotateX(-PI / 2);
  const colors = [0x68e5ff, 0xff6228, 0x32ffcf, 0xffc055];
  function shrine(index) {
    const [name, sx, sy, sz, yaw] = sites[index],
      hue = colors[index];
    const group = new T.Group();
    world.add(group);
    group.name = name;
    group.position.set(sx, sy, sz);
    group.rotation.y = yaw;
    monuments.push({ group, sx, sz });
    const { add, finish } = batches(group);
    const shine = glow(hue, 3.2),
      hot = glow(0xffd49a, 2.7);
    const black = 0x28334a,
      bronze = 0xb47749,
      stone = 0x564e60;
    const mat = new T.MeshBasicMaterial({ color: shine });
    const crystal = new T.MeshStandardMaterial({
      color: hue,
      emissive: hue,
      emissiveIntensity: 0.26,
      roughness: 0.18,
      flatShading: true,
      metalness: 0.46,
    });
    const dx = cos(yaw),
      dz = sin(yaw);
    function wallAt(x, z, radius, height) {
      const wx = sx + dx * x + dz * z,
        wz = sz - dz * x + dx * z;
      solid(wx, wz, radius, radius, sy + height);
      const width = min(59, radius * 6.8);
      add(footprint, occlusion, 0xffffff, x, 0.043, z, width, 1, width);
      if (height > 8) {
        anchors.push({
          x: wx - dz * (radius + 0.2),
          y: sy + height + 0.35,
          z: wz + dx * (radius + 0.2),
          name,
        });
      }
    }
    function beacon(x, z, h, rad = 1.6) {
      wallAt(x, z, rad, h);
      add(stem, tintedRock, black, x, h * 0.5, z, rad, h, rad);
      for (const pct of [0.05, 0.13, 0.77, 0.87, 0.97]) {
        const w = rad * (1.16 - pct * 0.23);
        add(stem, forge, bronze, x, h * pct, z, w, 0.58, w);
      }
      add(stem, ember, shine, x, h * 0.92, z, 0.84 * rad, h * 0.058, 0.84 * rad);
      add(spire, crystal, 0xd6fcff, x, h + rad, z, 0.9 * rad, 3.3 * rad, 0.9 * rad);
      for (const side of [-1, 1])
        add(box, ember, hot, x + side * rad * 0.47, h * 0.5, z + rad * 0.74, 0.093, h * 0.62, 0.09);
    }
    // Paved circular landing, brass inlay and a light trail to the focus.
    const court = new T.CircleGeometry(12.2, 64).rotateX(-PI / 2);
    const uv = court.attributes.uv;
    for (let u = 0; u < uv.count; u++) uv.setXY(u, uv.getX(u) * 7, uv.getY(u) * 7);
    const paved = new T.Mesh(
      court,
      new T.MeshStandardMaterial({ ...survey.cobblestone_floor_03, color: 0xbbc4c9, roughness: 0.62 }),
    );
    paved.position.y = 0.015;
    paved.receiveShadow = true;
    group.add(paved);
    for (const rad of [4, 8, 11.75])
      add(
        torus,
        rad === 8 ? ember : forge,
        rad === 8 ? shine : bronze,
        0,
        0.026,
        0,
        rad,
        rad,
        0.33,
        PI * 0.5,
      );
    for (let q = 0; q < 60; q++) {
      const a = (q * circle) / 60;
      add(
        box,
        forge,
        q % 3 ? stone : bronze,
        10 * cos(a),
        0.034,
        10 * sin(a),
        q % 3 ? 0.72 : 2.51,
        0.03,
        0.18,
        0,
        -a,
      );
    }
    // Bronze edging, partly broken stone pavers and recessed waylights.
    for (let j = 0; j < (index === 1 ? 4 : 13); j++) {
      for (let p = 0; p < 3; p++) {
        const ox = 2.17 * (p - 1),
          oz = -13.25 - j * 2.52;
        add(
          box,
          tintedRock,
          [0x6e7784, 0x758192, 0x747882, 0x616a7a][(p * j + j) % 4],
          ox,
          -0.016,
          oz,
          2.15,
          0.066,
          2.43,
          0,
          0.013 * sin(j * 9 + p),
        );
      }
      for (let sign of [-1, 1])
        add(box, forge, bronze, 3.6 * sign, 0.026, -13 - j * 2.52, 0.067, 0.053, 2.46);
      if (j % 3 === 0) add(spire, ember, shine, 0, 0.036, -13.25 - j * 2.52, 0.14, 0.015, 0.62);
    }
    for (let side of [-1, 1])
      for (let j = 0; j < 15; j++) {
        add(box, ember, shine, side * 3.45, 0.047, -12.4 - 2.55 * j, 0.14, 0.052, 1.43);
        if (j % 4 === 0) beacon(side * 8, -8 - j * 2.6, 5 + j * 0.71, 0.85);
      }
    if (index === 0) {
      // Frosted nave, flying buttresses and a stained-glass rose window.
      for (let q = -3; q <= 3; q++) {
        const x = q * 11 + Math.sign(q) * 5,
          h = 76 - abs(q) * 13;
        if (q) beacon(x, -52, h, 4.4);
        for (let j = 0; j < 6; j++) {
          const side = j % 2 ? -1 : 1;
          add(
            spire,
            crystal,
            0xe4f4ff,
            x + Math.sign(q || side) * (j + 1) + (q <= 0 ? -18 : 33),
            h * 0.45,
            -69 - j * 1.7,
            5.3,
            h * (0.6 + random() * 0.26),
            6,
            0.07 * side,
            0,
            side * 0.09,
          );
        }
      }
      const rose = new T.Group();
      rose.position.set(0, 23, -44);
      group.add(rose);
      for (const [rad, metal] of [
        [6, true],
        [7, false],
        [14, true],
        [15, false],
      ]) {
        const rim = new T.Mesh(torus, metal ? forge : mat);
        rim.scale.set(rad, rad, 4);
        rose.add(rim);
      }
      for (let k = 0; k < 16; k++) {
        const a = (circle * k) / 16;
        add(
          torus,
          ember,
          k % 2 ? shine : hot,
          9.3 * cos(a),
          23 + 9.3 * sin(a),
          -44,
          5.3,
          1.41,
          4.7,
          0,
          0,
          a,
        );
        add(spire, forge, bronze, 15 * cos(a), 23 + 15 * sin(a), -44, 3.1, 0.55, 0.66, 0, 0, a);
      }
      for (const side of [-1, 1])
        for (let j = 0; j < 6; j++) {
          const x = side * (16 + j * 4.4),
            z = -40 + j * 7;
          beacon(x, z, 38 - j * 4.2, 1.7);
          add(box, forge, 0x9cc5cf, x - side * 6, 25 - j * 2, z, 0.8, 32, 1.17, 0, 0, -side * 0.42);
        }
      animations.push((time) => {
        rose.rotation.z = time * 0.032;
      });
    }
    if (index === 1) {
      // Suspended hammer inside a monumental forge.
      for (const side of [-1, 1]) {
        for (let k = 0; k < 10; k++) {
          const x = side * (18 + random() * 24),
            h = 13 + random() * 23;
          add(stem, tintedRock, 0x392e37, x, h * 0.5 - 4, -55 + k * 5, 5, h + 8, 4.9);
          add(stem, ember, shine, x, h - 1, -55 + k * 5, 4, 1.1, 4);
          wallAt(x, -55 + k * 5, 3.8, h);
        }
        for (let j = 0; j < 23; j++) {
          const angle = side * (j % 2) * PI * 0.5;
          add(
            torus,
            forge,
            bronze,
            side * (13 + j * 0.43),
            28 + j * 1.83,
            -57,
            1.08,
            1.6,
            6.7,
            0,
            angle,
          );
        }
      }
      const hammer = new T.Group();
      group.add(hammer);
      const head = new T.Mesh(box, forge);
      head.scale.set(26, 10, 11);
      hammer.add(head);
      const shaft = new T.Mesh(stem, new T.MeshStandardMaterial({ color: 0x643521, metalness: 0.42 }));
      shaft.position.y = 22;
      shaft.scale.set(1.9, 37, 1.9);
      hammer.add(shaft);
      for (let j = -2; j <= 2; j++) {
        const band = new T.Mesh(box, mat);
        band.scale.set(j ? 0.65 : 1.4, 10.5, 11.65);
        band.position.x = j * 5.8;
        hammer.add(band);
      }
      for (let level = 0; level < 6; level++) {
        add(stem, forge, black, 0, 0.73 + level * 1.35, -57, 18 - level, 1.56, 18 - level);
        add(stem, ember, shine, 0, 1.26 + level * 1.35, -57, 17.85 - level, 0.32, 17.85 - level);
      }
      wallAt(0, -57, 13, 8.26);
      hammer.position.z = -57;
      const spark = new T.Mesh(torus, mat);
      spark.rotation.x = PI / 2;
      spark.position.set(0, 8.7, -57);
      group.add(spark);
      animations.push((time) => {
        const phase = (time * 0.24) % 1;
        hammer.position.y = 13.9 + 15 * clamp(phase < 0.75 ? phase * 2.2 : (1 - phase) * 4) ** 0.72;
        spark.scale.setScalar(0.5 + phase * 46);
        spark.visible = phase < 0.61;
      });
    }
    if (index === 2) {
      // Vault of pearlescent ribs. The constellation above it swims
      // through the air along a helical course, tail following the head.
      for (const side of [-1, 1])
        for (let j = 0; j < 9; j++) {
          const width = 15 + 3 * sin(j * 0.74),
            z = -12 - j * 5;
          for (let k = 0; k < 8; k++) {
            const a = k * 0.186;
            add(
              stem,
              tintedRock,
              0xeee7cb,
              side * width * cos(a),
              3 + width * 1.6 * sin(a),
              z,
              1.51 - k * 0.135,
              5.4,
              1.2,
              0,
              0,
              side * a * 0.88,
            );
            if (k === 7)
              add(
                spire,
                ember,
                shine,
                side * width * cos(a),
                3 + width * 1.6 * sin(a),
                z,
                0.47,
                2.8,
                0.47,
                0,
                0,
                side * 1.22,
              );
          }
          wallAt(side * width, z, 1.3, 13);
          for (let k = 0; k < 6; k++) {
            const x = side * (21 + random() * 22),
              h = 1 + random() * 4;
            add(stem, tintedRock, 0xdfafa8, x, h * 0.49, z, 0.19, h, 0.19);
            add(basalt, crystal, k % 2 ? 0xfc648c : 0x64ffc4, x, h, z, 2.9, 1.12, 2.9, 0, k);
          }
        }
      const vertebrae = new T.InstancedMesh(basalt, crystal, 40),
        fins = new T.InstancedMesh(spire, mat, 40);
      for (const item of [vertebrae, fins]) {
        item.frustumCulled = false;
        group.add(item);
      }
      animations.push((time) => {
        if (!group.visible) return;
        for (let j = 0; j < 40; j++) {
          const a = time * 0.21 - j * 0.058,
            r = 4.4 * (1 - j / 43) ** 0.77;
          matrix.position.set(47 * sin(a), 41 + 8 * sin(3 * a), -41 + 26 * cos(a));
          matrix.rotation.set(0.0, a, 0.25 * sin(3 * a));
          matrix.scale.set(3.3, r, r);
          matrix.updateMatrix();
          vertebrae.setMatrixAt(j, matrix.matrix);
          matrix.position.y += r * 0.58;
          matrix.rotation.z = 0.51 + sin(7 * a) * 0.28;
          matrix.scale.set(0.6, r * 1.34, r * 0.89);
          matrix.updateMatrix();
          fins.setMatrixAt(j, matrix.matrix);
        }
        vertebrae.instanceMatrix.needsUpdate = fins.instanceMatrix.needsUpdate = true;
      });
    }
    if (index === 3) {
      // A brass orrery with counter-rotating hoops and a solar aperture.
      for (const side of [-1, 1])
        for (let j = 0; j < 6; j++)
          beacon(side * (17 + 4 * j), -36 + 22 * sin(j * 0.8), 28 + 12 * sin(j), 1.77);
      const lens = new T.Group();
      group.add(lens);
      lens.position.set(0, 25, -50);
      const orb = new T.Mesh(
        new T.SphereGeometry(8, 36, 28),
        new T.MeshStandardMaterial({ color: 0x280914, roughness: 0.23, metalness: 0.71 }),
      );
      lens.add(orb);
      for (let j = 0; j < 8; j++) {
        const ring = new T.Mesh(torus, j % 2 ? forge : mat);
        lens.add(ring);
        const r = 8.4 + j * 2.14;
        ring.scale.set(r, r, j % 2 ? 21 : 6.1);
        animations.push((time) =>
          ring.rotation.set(
            0.66 * sin(time * 0.31 + j),
            time * (j % 2 ? 0.1 : -0.17) + j * 0.32,
            0.14 * time,
          ),
        );
      }
      for (let j = 0; j < 72; j++) {
        const a = (circle * j) / 72;
        add(
          spire,
          j % 3 ? forge : ember,
          j % 3 ? bronze : shine,
          27 * cos(a),
          25 + 27 * sin(a),
          -50,
          j % 3 ? 1.72 : 5.3,
          0.52,
          0.62,
          0,
          0,
          a,
        );
      }
    }
    instances += finish();
    const points = new Float32Array((ri ? 156 : 381) * 3);
    for (let j = 0; j < points.length; j += 3) {
      points[j] = random() * 76 - 38;
      points[j + 1] = random() * 43;
      points[j + 2] = 8 - random() * 69;
    }
    const geo = new T.BufferGeometry();
    geo.setAttribute("position", new T.BufferAttribute(points, 3));
    const motes = new T.Points(
      geo,
      new T.PointsMaterial({
        size: 0.18,
        color: shine,
        transparent: true,
        opacity: 0.79,
        blending: T.AdditiveBlending,
        depthWrite: false,
      }),
    );
    group.add(motes);
    animations.push((time) => {
      motes.position.y = 2 * sin(time * 0.64);
      motes.position.x = 2.2 * sin(time * 0.32 + index);
    });
  }
  function build() {
    if (built) return;
    built = true;
    bake();
    for (let z = -limit; z < limit; z += span)
      for (let x = -limit; x < limit; x += span) {
        if (extent(x + span / 2, z + span / 2) < 500) continue;
        terrainChunk(x, z);
      }
    const seaMaterial = n.reflectionTargets.water.material;
    // Continue the original ocean's surface past the level edge, using the
    // same light, reflected sky, rainfall and wind uniforms.
    for (const [x, z, w, d] of [
      [0, -1500, 4600, 2000],
      [0, 1500, 4600, 2000],
      [-1400, 0, 1800, 1000],
      [1400, 0, 1800, 1000],
    ]) {
      const water = new T.Mesh(new T.PlaneGeometry(w, d).rotateX(-PI / 2), seaMaterial);
      water.position.set(x, -0.042, z);
      world.add(water);
    }
    sites.forEach((_, idx) => shrine(idx));
    const aura = new T.PointLight(0x80ddee, 0, 58, 2);
    world.add(aura);
    animations.push((time) => {
      let best = Infinity,
        site;
      const player = l.occupied ? l.position : G;
      for (const [k, [, x, y, z, yaw]] of sites.entries()) {
        const d = hypot(x - player.x, z - player.z);
        if (d < best) {
          best = d;
          site = k;
        }
      }
      if (best > 115) {
        aura.intensity = 0;
        return;
      }
      const [, x, y, z, yaw] = sites[site];
      aura.position.set(x - 14 * sin(yaw), y + 12, z - 14 * cos(yaw));
      aura.color.setHex(colors[site]);
      aura.intensity = (1320 + 94 * sin(time * 3)) * (1 - smooth(75, 115, best));
    });
  }
  let anchorCount = -1;
  function update(play, dt, time) {
    const active = realm.active;
    if (world.visible !== active) {
      world.visible = active;
      if (active) build();
      // Keep the two distant landscape meshes outside the expanded area.
      for (const mesh of shells) mesh.scale.set(active ? 2.83 : 1, active ? 1.7 : 1, active ? 2.83 : 1);
      if (!active) {
        const marks = new Set(anchors);
        for (let j = i.anchors.length - 1; j >= 0; j--)
          if (marks.has(i.anchors[j])) i.anchors.splice(j, 1);
        anchorCount = -1;
      }
    }
    if (!active) return;
    if (i.anchors.length !== anchorCount || i.anchors.at(-1) !== anchors.at(-1)) {
      if (!i.anchors.includes(anchors[0])) i.anchors.push(...anchors);
      anchorCount = i.anchors.length;
    }
    const eye = l.occupied ? l.position : G,
      low = ri || f === "Performance";
    nearTiles = visibleTiles = 0;
    for (const tile of chunks) {
      const dist = hypot(tile.x - eye.x, tile.z - eye.z);
      const near = dist < (low ? 306 : 366);
      tile.mesh.visible = dist < (low ? 856 : 1160);
      if (tile.mesh.visible) visibleTiles++;
      tile.grove.visible = dist < (low ? 356 : 491);
      if (near) nearTiles++;
      const lod = near ? tile.hi : tile.lo;
      if (tile.mesh.geometry.index !== lod) tile.mesh.geometry.setIndex(lod);
    }
    for (const { group, sx, sz } of monuments)
      group.visible = hypot(sx - eye.x, sz - eye.z) < (low ? 565 : 905);
    for (const animate of animations) animate(time);
  }
  return {
    sites,
    update,
    sample,
    returnInside,
    stats: () => ({
      active: world.visible,
      bound: realm.active ? 1080 : 395,
      biomes: sites.length,
      towers,
      chunks: chunks.length,
      nearTiles,
      visibleTiles,
      instances,
      anchors: anchors.length,
    }),
  };
})();
