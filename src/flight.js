// Fixed-step swing. The tether can pull, never push. The reel pulls
// fastest near the street, then pays out as the rider gains height.
Se += pe;
w += pe;
if (M > 0) {
  const kick = Math.sin(Math.PI * (1 - M / 0.245)) * Math.min(M, pe);
  M = Math.max(0, M - pe);
  o.y += kick * 50;
  o.x -= pt * kick * 21;
  o.z -= ut * kick * 21;
}
if (I && (He += pe) > 0.13) {
  He = 0;
  gt(Ye - Ve * 0.52);
  if (Se > 1.18) {
    c.subVectors(a, i);
    const behind = -c.x * pt - c.z * ut;
    if (behind < -12 && o.y > 0) {
      ct();
      ve = 0.13;
      ce = "vault";
    }
  }
}
if (_) {
  c.subVectors(i, a);
  const distance = c.length();
  c.multiplyScalar(1 / Math.max(0.001, distance));
  const height = Li((be - 4) / 16, 0, 1);
  const takeIn = reel ? 15 : be < 9 ? 9.8 : Se < 0.32 ? 4.1 : 1.15 - height * 2.75;
  re = Li(Math.min(re - takeIn * pe, distance + 1.1), 5, 118);
  const speed = Math.hypot(o.x, o.z);
  const push = Li(1 - speed / 34, 0.05, 1) * (ht ? 18 : 13);
  const lateral = o.x * ut - o.z * pt;
  const steer = Ve * Li(speed, 13, 32) - lateral * (0.36 + 0.58 * Math.abs(Ve));
  const fx = ut * steer - pt * ye * push,
    fz = -pt * steer - ut * ye * push;
  const radial = fx * c.x + fz * c.z;
  o.x += (fx - radial * c.x) * pe;
  o.z += (fz - radial * c.z) * pe;
  o.y -= radial * c.y * pe;
  if (distance > re - 0.18) {
    const rate = o.dot(c);
    if (rate > -takeIn) o.addScaledVector(c, (-takeIn - rate) * (1 - Math.exp(-pe * 20)));
  }
  // Slide along the tangent when approaching a wall at speed.
  if (speed > 3) {
    const wall = n.nearWall(i.x, i.y, i.z, 0.85 + speed * 0.23);
    if (wall) {
      const into = o.x * wall.nx + o.z * wall.nz;
      if (into < 0) {
        const side = Math.sign(o.x * wall.nz - o.z * wall.nx || Ve || 1);
        const accel = -into * pe * 7;
        o.x += accel * (wall.nx + 0.74 * side * wall.nz);
        o.z += accel * (wall.nz - 0.74 * side * wall.nx);
        o.y += accel * 0.36;
        if (wall.distance < 1.8 && ne?.structureId === wall.id) {
          Se = Math.max(0.68, Se);
          gt(Ye);
        }
      }
    }
  }
}
// Pump at the low point. Redirect part of the incoming speed up the
// arc, even if the next anchor briefly leaves slack in the new line.
if (_ && I && pump <= 0 && ((be < 8.6 && o.y < -4.5) || (be < 4.1 && o.y < 0))) pump = 0.39;
if (_ && pump > 0) {
  pump = Math.max(0, pump - pe);
  const travel = Math.hypot(o.x, o.z);
  const lift = Li((15 - o.y) * 9, 0, 96) * pe * Math.min(1, pump * 14);
  const spent = Math.max(0, 2 * o.y * lift + lift * lift) * 0.54;
  const ratio = Math.sqrt(Math.max(0.78, 1 - spent / Math.max(1, travel * travel)));
  o.x *= ratio;
  o.z *= ratio;
  o.y += lift;
}
