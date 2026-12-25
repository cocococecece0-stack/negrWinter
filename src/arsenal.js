// Bake painted metalwork into one mesh per model instead of drawing each bolt.
function buildEquipment(T) {
  const box = new T.BoxGeometry(),
    tube = new T.CylinderGeometry(1, 1, 1, 20),
    sphere = new T.SphereGeometry(1, 20, 12);
  const material = new T.MeshStandardMaterial({ vertexColors: true, metalness: 0.54, roughness: 0.37 });
  const iron = 0x314350,
    shadow = 0x121b25,
    trim = 0x9fa9a9,
    brass = 0xd48b4d,
    sand = 0x89735b;
  function bake(paint) {
    const p = [],
      n = [],
      c = [],
      ix = [],
      uv = [],
      temp = new T.Object3D(),
      vec = new T.Vector3();
    function add(geometry, color, x, y, z, a, b, d, rx = 0, ry = 0, rz = 0) {
      temp.position.set(x, y, z);
      temp.scale.set(a, b, d);
      temp.rotation.set(rx, ry, rz);
      temp.updateMatrix();
      const normal = new T.Matrix3().getNormalMatrix(temp.matrix),
        offset = p.length / 3,
        rgb = new T.Color(color);
      for (let j = 0; j < geometry.attributes.position.count; j++) {
        p.push(
          ...vec
            .fromBufferAttribute(geometry.attributes.position, j)
            .applyMatrix4(temp.matrix)
            .toArray(),
        );
        n.push(
          ...vec.fromBufferAttribute(geometry.attributes.normal, j).applyNormalMatrix(normal).toArray(),
        );
        c.push(rgb.r, rgb.g, rgb.b);
        uv.push(geometry.attributes.uv.getX(j), geometry.attributes.uv.getY(j));
      }
      for (const j of geometry.index.array) ix.push(j + offset);
    }
    paint(
      (...a) => add(box, ...a),
      (color, z, length, radius, y = 0, x = 0) =>
        add(tube, color, x, y, z, radius, length, radius, Math.PI / 2),
      add,
    );
    const geo = new T.BufferGeometry();
    for (const [name, arr, count] of [
      ["position", p, 3],
      ["normal", n, 3],
      ["color", c, 3],
      ["uv", uv, 2],
    ])
      geo.setAttribute(name, new T.Float32BufferAttribute(arr, count));
    geo.setIndex(ix);
    const mesh = new T.Mesh(geo, material);
    mesh.castShadow = mesh.receiveShadow = true;
    return mesh;
  }
  const launcher = bake((b, c, add) => {
    c(iron, 0, 1.09, 0.061);
    c(shadow, 0.47, 0.23, 0.077);
    c(brass, 0.55, 0.028, 0.084);
    c(sand, 0.218, 0.333, 0.072);
    for (let j = 0; j < 13; j++) c(j % 3 ? shadow : sand, 0.075 + j * 0.025, 0.009, 0.074);
    for (let j = 0; j < 6; j++) c(j % 2 ? iron : trim, -0.52 + j * 0.065, 0.021, 0.067);
    add(tube, 0x64714e, 0, 0, -0.681, 0.009, 0.305, 0.089, -Math.PI / 2);
    c(shadow, -0.539, 0.048, 0.091);
    b(iron, 0, -0.065, -0.03, 0.074, 0.088, 0.3);
    b(shadow, 0, -0.154, -0.117, 0.059, 0.129, 0.078, -0.19);
    b(shadow, 0, -0.114, -0.23, 0.065, 0.105, 0.072, 0.13);
    b(iron, 0.042, 0.067, -0.16, 0.04, 0.086, 0.07);
    c(shadow, -0.16, 0.206, 0.034, 0.123, 0.042);
    c(brass, -0.24, 0.016, 0.036, 0.123, 0.042);
    c(0x45e4ee, -0.053, 0.008, 0.027, 0.123, 0.042);
  });
  const rifle = bake((b, c) => {
    b(iron, 0, 0, -0.1, 0.092, 0.118, 0.36);
    b(shadow, 0, -0.012, 0.143, 0.062, 0.068, 0.19);
    b(iron, 0, -0.029, 0.228, 0.072, 0.143, 0.049);
    b(shadow, 0, -0.117, -0.069, 0.054, 0.135, 0.08, -0.29);
    b(sand, 0, -0.107, -0.211, 0.062, 0.17, 0.106, 0.13);
    b(brass, 0, -0.197, -0.224, 0.068, 0.023, 0.109, 0.13);
    c(shadow, -0.421, 0.34, 0.026);
    c(iron, -0.594, 0.097, 0.042);
    for (let j = 0; j < 9; j++) b(j === 3 ? brass : iron, 0, 0, -0.28 - j * 0.024, 0.08, 0.085, 0.018);
    for (let j = 0; j < 13; j++) b(trim, 0, 0.065, -0.252 + j * 0.026, 0.054, 0.012, 0.012);
    c(iron, -0.086, 0.124, 0.045, 0.107);
    c(0x46d4fb, -0.02, 0.012, 0.036, 0.107);
  });
  const craft = bake((b, c, add) => {
    add(sphere, iron, 0, 0, 0, 0.67, 0.38, 0.73);
    b(shadow, 0, -0.13, -0.35, 0.92, 0.25, 0.68);
    for (const dx of [-1, 1])
      for (const dz of [-1, 1]) {
        b(sand, 0.46 * dx, 0, 0.43 * dz, 0.83, 0.102, 0.136, 0, -dx * dz * 0.81);
        add(tube, shadow, 0.86 * dx, 0.07, 0.81 * dz, 0.395, 0.087, 0.395);
        add(tube, iron, 0.86 * dx, 0.127, 0.81 * dz, 0.34, 0.023, 0.34);
        add(tube, brass, 0.86 * dx, 0.14, 0.81 * dz, 0.105, 0.09, 0.105);
      }
    c(trim, -0.72, 0.16, 0.166, -0.074);
    c(shadow, -0.82, 0.09, 0.14, -0.074);
  });
  const engineLight = new T.MeshBasicMaterial({ color: new T.Color(4, 0.13, 0.028) });
  const eye = new T.Mesh(sphere, engineLight);
  eye.scale.set(0.11, 0.088, 0.04);
  eye.position.set(0, -0.07, -0.871);
  craft.add(eye);
  for (const dx of [-1, 1]) {
    const line = new T.Mesh(box, engineLight);
    line.scale.set(0.44, 0.04, 0.047);
    line.position.set(dx * 0.86, 0.099, -1.13);
    craft.add(line);
  }
  return { launcher, rifle, craft };
}
