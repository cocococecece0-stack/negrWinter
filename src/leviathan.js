// Orra, the tide bearer. The body, sails and filaments live in a single
// coordinate system. Local -X points to the nose, Y up, Z across the wings.
const leviathan = (() => {
  const T = Ti,
    pi = Math.PI,
    tau = 2 * pi,
    { sin, cos, pow } = Math;
  const vec = (...a) => new T.Vector3(...a);
  const group = new T.Group();
  group.name = "Orra / tide bearer";
  group.visible = false;
  e.add(group);
  const phase = { value: 0 };
  const uniforms = { age: phase };
  // A travelling caudal wave grows from the shoulders towards the tail.
  // Limited fin flex keeps the bony roots fixed to the ribs.
  const vertex = `
    uniform float age;
    attribute vec3 ink;
    attribute vec3 joint;
    varying vec3 tint, N, viewDir;
    varying vec2 coord;
    varying float style, distanceToEye;
    void main(){
      float u=clamp((position.x+15.)/43.,0.,1.);
      float theta=age*1.62-u*6.25+2.95;
      float amp=.48+u*u*4.5;
      float trail=max(0.,position.x-26.);
      float dive=sin(theta)*amp+trail*.24*sin(age*1.63-6.25+2.95-.087*trail);
      float yaw=.76*u*sin(theta-.83)+.04*trail*cos(.11*trail-age);
      float slope=cos(theta)*amp*(-6.25/43.)+sin(theta)*9.*u/43.;
      float flap=sin(age*1.36-.82*joint.x+.22)*.32*joint.x;
      float wave=sin(age*2.2-joint.y*7.)*joint.y;
      vec3 b=position;
      b.y+=abs(b.z)*flap+wave*1.19;
      b.z+=wave*sign(b.z)*.88;
      b.y+=dive; b.z+=yaw;
      vec3 n=normal;
      n.x-=slope*n.y;
      n.z-=flap*sign(b.z)*n.y;
      N=normalMatrix*n;
      vec4 mv=modelViewMatrix*vec4(b,1.);
      viewDir=-mv.xyz;
      distanceToEye=length(viewDir);
      tint=ink; coord=uv; style=joint.z;
      gl_Position=projectionMatrix*mv;
    }`;
  const fragment = `
    uniform float age;
    varying vec3 tint,N,viewDir;
    varying vec2 coord;
    varying float style,distanceToEye;
    void main(){
      vec3 n=normalize(N),v=normalize(viewDir);
      if(dot(n,v)<0.)n=-n;
      vec3 l=normalize(vec3(-.58,.76,.42));
      float facing=clamp(dot(n,v),0.,1.);
      float rim=pow(1.-facing,2.3);
      float light=.26+.91*max(dot(l,n),0.);
      float gleam=pow(max(dot(n,normalize(l+v)),0.),38.);
      float u=coord.x, w=coord.y;
      float pulse=.5+.5*cos(age*2.4-u*14.);
      vec3 opal=mix(vec3(.09,.39,.55),vec3(.56,.29,.88),.5+.5*cos(10.*facing-u*8.+w*7.));
      vec3 c=tint*light+opal*rim*.73+vec3(gleam*.49);
      if(style<.5){
        // Staggered overlapping scales, throat grooves and a luminous
        // lateral line. The scale pattern fades below pixel resolution.
        float flank=abs(w*2.-1.);
        float ventral=1.-smoothstep(.29,.47,flank);
        float y=w*29.;
        float x=u*58.+.5*mod(floor(y),2.);
        float q=fract(y)-.5;
        float scale=fract(x+.74*q*q);
        float coverage=1.-smoothstep(.34,1.,fwidth(u)*58.);
        float ribs=.45+.55*abs(sin(w*54.+u*2.3));
        c*=mix(1.,.69+.32*scale+.29*smoothstep(.73,.93,scale),coverage);
        c=mix(c,c*ribs,ventral*coverage);
        float line=flank-.459-.04*sin(11.*u);
        float seam=exp(-145.*abs(line));
        float spots=smoothstep(.62,.92,cos(117.*u))*exp(-2700.*pow(abs(line-.049),2.));
        c+=vec3(.15,1.25,1.34)*(seam+spots)*(.33+pulse)*smoothstep(.05,.24,u);
        c+=opal*.13*(1.-ventral)*pulse;
      }else if(style<1.5){
        // Thin iridescent tissue between the radial bones.
        float pleat=abs(sin(w*31.416+.8*sin(4.*u)));
        c*=.68+.34*pleat;
        c+=opal*(.3+.48*pulse)*pow(u,1.45);
        c+=vec3(.24,.89,.91)*(.18+.46*pulse)*smoothstep(.91,.99,u);
      }else if(style>2.5){
        c=tint*(.83+.24*pulse);
      }
      float haze=smoothstep(130.,560.,distanceToEye);
      c=mix(c,vec3(.13,.125,.215),haze*.87);
      gl_FragColor=vec4(c,1.);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`;
  const shimmer = `
    uniform float age;
    varying vec3 tint;
    varying vec2 coord;
    varying float distanceToEye;
    void main(){
      float fall=smoothstep(0.,.047,coord.x)*(1.-smoothstep(.02,.93,coord.x));
      float core=pow(max(0.,1.-abs(coord.y*2.-1.)),2.);
      float flicker=.77+.23*cos(.6*age+coord.x*14.);
      gl_FragColor=vec4(tint,core*fall*flicker*(1.-smoothstep(140.,380.,distanceToEye)));
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`;
  const opaque = new T.ShaderMaterial({
    vertexShader: vertex,
    fragmentShader: fragment,
    uniforms,
    side: T.DoubleSide,
  });
  const glow = new T.ShaderMaterial({
    vertexShader: vertex,
    fragmentShader: shimmer,
    uniforms,
    side: T.DoubleSide,
    transparent: true,
    depthWrite: false,
    blending: T.AdditiveBlending,
  });
  glow.forceSinglePass = true;
  const gold = [1.2, 0.52, 0.125],
    ivory = [2.15, 1.14, 0.39],
    midnight = [0.021, 0.018, 0.075];
  const abyss = [0.014, 0.052, 0.132],
    pearl = [0.63, 0.68, 0.72],
    spark = [0.35, 3, 3.1];
  const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
  const clamp = (x) => Math.min(1, Math.max(0, x));
  // Bake each LOD into at most two opaque draw calls. No scene nodes or
  // materials are created per scale, fin ray, eye, or branching antler.
  function batch() {
    const points = [],
      colors = [],
      coords = [],
      joints = [],
      indices = [];
    function sheet(n, m, sample, paint, kind = 2, flex = 0, whisker = 0) {
      let start = points.length / 3;
      for (let i = 0; i <= n; i++)
        for (let j = 0; j <= m; j++) {
          const u = i / n,
            v = j / m,
            a = sample(u, v);
          const c = typeof paint === "function" ? paint(u, v) : paint;
          points.push(a.x, a.y, a.z);
          colors.push(...c);
          coords.push(u, v);
          joints.push(typeof flex === "function" ? flex(u) : flex * u, whisker * u, kind);
          if (i && j) {
            const q = start + i * (m + 1) + j;
            indices.push(q - m - 2, q - 1, q, q - m - 2, q, q - m - 1);
          }
        }
    }
    function tube(knots, thickness, paint, kind = 2, flex = 0, feel = 0, steps = 12, sides = 6) {
      const path = new T.CatmullRomCurve3(knots);
      const frame = path.computeFrenetFrames(steps, false);
      const centers = Array.from({ length: steps + 1 }, (_, q) => path.getPointAt(q / steps));
      sheet(
        steps,
        sides,
        (u, v) => {
          const k = Math.round(u * steps),
            r = typeof thickness === "function" ? thickness(u) : thickness;
          return centers[k]
            .clone()
            .addScaledVector(frame.normals[k], cos(v * tau) * r)
            .addScaledVector(frame.binormals[k], sin(v * tau) * r);
        },
        paint,
        kind,
        flex,
        feel,
      );
    }
    function oval(center, size, paint, kind = 2) {
      sheet(
        10,
        16,
        (u, v) =>
          vec(
            center.x + size[0] * cos(u * pi),
            center.y + size[1] * sin(u * pi) * cos(v * tau),
            center.z + size[2] * sin(u * pi) * sin(v * tau),
          ),
        paint,
        kind,
      );
    }
    function build(name, material) {
      const geo = new T.BufferGeometry();
      for (const [id, array, count] of [
        ["position", points, 3],
        ["ink", colors, 3],
        ["uv", coords, 2],
        ["joint", joints, 3],
      ])
        geo.setAttribute(id, new T.Float32BufferAttribute(array, count));
      geo.setIndex(indices);
      geo.computeVertexNormals();
      geo.computeBoundingSphere();
      geo.boundingSphere.radius += 9;
      const mesh = new T.Mesh(geo, material);
      mesh.name = name;
      group.add(mesh);
      return mesh;
    }
    return { sheet, tube, oval, build };
  }
  const shell = batch(),
    jewelry = batch(),
    ribbons = batch();
  // Section profiles: station, vertical offset, half-depth, half-beam.
  const profile = [
    [-23.6, 0.03, 0.13, 0.28],
    [-23.1, 0.13, 1.12, 1.77],
    [-21.5, 0.24, 2.06, 2.79],
    [-19.7, 0.39, 2.75, 3.36],
    [-16.9, 0.62, 3.52, 3.93],
    [-13, 0.75, 4.08, 4.18],
    [-8.3, 0.44, 4.26, 4.04],
    [-3, 0.18, 3.86, 3.82],
    [3, 0.08, 3.17, 3.15],
    [9, 0, 2.29, 2.45],
    [15, -0.17, 1.45, 1.48],
    [21, -0.36, 0.91, 0.94],
    [25, -0.23, 0.57, 0.73],
    [27, 0, 0.18, 0.21],
  ];
  function radius(x) {
    let i = 1;
    while (i < profile.length - 1 && x > profile[i][0]) i++;
    const a = profile[i - 1],
      b = profile[i];
    return mix(a, b, clamp((x - a[0]) / (b[0] - a[0])));
  }
  function body(x, q, lift = 0) {
    const [, offset, h, w] = radius(x);
    return vec(x, offset + (h + lift) * cos(q), (w + lift) * sin(q));
  }
  shell.sheet(
    ri ? 60 : 88,
    ri ? 28 : 42,
    (u, v) => body(-23.6 + 50.6 * u, v * tau),
    (u, v) => {
      const angle = cos(v * tau);
      const blue = mix([0.012, 0.205, 0.292], midnight, clamp(angle + 0.12));
      return mix(blue, pearl, clamp((-angle - 0.18) * 2.65));
    },
    0,
  );
  for (const s of [-1, 1]) {
    const side = (x, y, z) => vec(x, y, z * s);
    // A jaw seam, an arched orbital shield and a luminous eye.
    const mouth = Array.from({ length: 15 }, (_, i) =>
      body(-23.59 + i * 0.54, s * (1.88 - 0.21 * pow(i / 14, 3)), 0.058),
    );
    shell.tube(mouth, 0.113, midnight);
    jewelry.tube(
      mouth.map((p) => p.clone().add(side(0, -0.14, 0))),
      0.046,
      ivory,
      3,
    );
    const eye = body(-17.96, s * 1.34, 0.045);
    shell.oval(eye, [0.87, 0.6, 0.28], midnight);
    jewelry.oval(eye.clone().add(side(-0.08, 0.04, 0.217)), [0.54, 0.37, 0.16], gold);
    shell.oval(eye.clone().add(side(-0.13, 0.04, 0.31)), [0.38, 0.28, 0.14], [4.8, 2.8, 0.57], 3);
    jewelry.oval(eye.clone().add(side(-0.18, 0.04, 0.444)), [0.077, 0.23, 0.047], midnight);
    shell.tube(
      [
        body(-20.4, 1.34 * s),
        body(-18.8, 1.12 * s, 0.19),
        body(-17, 1.06 * s, 0.29),
        body(-14.5, 1.03 * s, 0.39),
        side(-10, 4.3, 3.7),
      ],
      (u) => 0.051 + 0.31 * sin(u * pi),
      gold,
    );
    for (let k = 0; k < 4; k++) {
      const x = -15.9 + 1.13 * k;
      const gill = Array.from({ length: 7 }, (_, j) =>
        body(x + 0.72 * sin((j / 6) * pi), s * (1.3 + j * 0.132), 0.063),
      );
      jewelry.tube(gill, (u) => 0.035 + 0.058 * sin(u * pi), k === 0 ? ivory : spark, 3, 0, 0, 8, 5);
    }
    // Split, swept antlers grow out of the skull, with metallic tips.
    const horn = [
      body(-16.4, 0.53 * s, -0.2),
      side(-15, 5, 2.9),
      side(-12, 6.55, 3.8),
      side(-7.5, 7.3, 4.35),
      side(-4.1, 9.15, 4.7),
    ];
    const gild = (u) => mix(gold, ivory, u * u);
    shell.tube(horn, (u) => 0.67 * pow(1 - u, 1.23) + 0.017, gild, 2, 0, 0, 18, 9);
    jewelry.tube(
      [horn[2], side(-11.88, 8.07, 4.32), side(-10.51, 9.66, 4.7)],
      (u) => 0.36 * (1 - u) + 0.013,
      gild,
    );
    jewelry.tube(
      [horn[1], side(-15.25, 6.06, 3.4), side(-14.34, 7.54, 3.73)],
      (u) => 0.32 * (1 - u) + 0.01,
      gild,
    );
    // The filaments originate at the corners of the mouth.
    const beard = [
      body(-20.7, 1.93 * s),
      side(-22, -2.4, 4.31),
      side(-20.5, -4.5, 5.8),
      side(-15.7, -6.38, 6.08),
      side(-10, -6.74, 4.55),
      side(-6, -7.9, 5.8),
    ];
    shell.tube(beard, (u) => 0.108 * (1 - u) + 0.028, ivory, 3, 0, 1, 23, 5);
    jewelry.tube(
      [
        body(-18.1, 2.2 * s),
        side(-18, -3.44, 3.5),
        side(-14, -5.26, 4.86),
        side(-8.44, -5.32, 5.4),
        side(-3.25, -6.65, 4.42),
      ],
      (u) => 0.083 * (1 - u) + 0.015,
      spark,
      3,
      0,
      0.73,
      17,
      5,
    );
    // Pleated manta sails, with a thickened leading edge and a swept tip.
    const sail = (u, v) => {
      const fan = sin(pi * u),
        taper = 1 - pow(u, 2.26);
      const leading = -11.8 + 2.85 * u + 14.5 * u * u;
      const breadth = (14.1 + 1.44 * fan) * taper;
      const rib = 0.29 * cos(v * 10 * pi) * fan;
      return side(
        leading + v * breadth,
        -0.04 + 2.2 * fan + 0.4 * u + rib - 2.7 * v * taper + 0.8 * u * u,
        2.38 + 13.9 * u + (1.3 * cos(v * 10 * pi) - 2.1 * v) * u * taper,
      );
    };
    shell.sheet(
      ri ? 14 : 23,
      ri ? 19 : 32,
      sail,
      (u, v) => mix(mix(abyss, [0.12, 0.38, 0.52], v), [0.074, 0.95, 1.24], pow(u, 2.4)),
      1,
      1,
    );
    const at = (fn, v) => Array.from({ length: 15 }, (_, i) => fn(i / 14, v));
    for (let ray = 0; ray <= 5; ray++) {
      (ray ? jewelry : shell).tube(
        at(sail, ray / 5),
        (u) => (ray ? 0.075 : 0.22) * (1 - u) + 0.044,
        ray % 2 ? ivory : gold,
        ray === 0 ? 2 : 3,
        1,
        0,
        15,
        5,
      );
    }
    // Forked caudal fan and two narrow ventral stabilisers.
    const fluke = (u, v) =>
      side(
        21.72 + 7.9 * u * u + v * 5.12 * (1 - u * u),
        -0.23 + 2.1 * u * u + 0.6 * sin(pi * v),
        0.19 + 8.64 * u + 1.4 * v * sin(pi * u),
      );
    shell.sheet(15, 15, fluke, (u, v) => mix(abyss, [0.19, 0.88, 0.98], u * 0.61 + v * 0.38), 1, 0.37);
    shell.tube(at(fluke, 0), (u) => 0.19 * (1 - u) + 0.036, ivory, 3, 0.37, 0, 13, 5);
    shell.sheet(
      9,
      8,
      (u, v) => side(10 + 7 * u + 4 * v * (1 - u), -1.11 - 2.81 * u, 0.5 + 4.8 * u),
      (u) => mix(abyss, [0.08, 0.73, 0.86], u),
      1,
      0.48,
    );
    for (let k = 0; k < 3; k++) {
      const end = fluke(1 - 0.097 * k, 0.39);
      ribbons.sheet(
        32,
        4,
        (u, v) => {
          const point = end.clone();
          point.x += u * (24 - 3 * k);
          point.y +=
            (v - 0.5) * (1.31 - u * 0.65) * Math.min(0.18 + 6 * u, 1) +
            0.52 * (sin(u * 8 + k) - sin(k)) -
            u * k * 0.42;
          point.z += u * s * (k - 1) * 2.55;
          return point;
        },
        k === 1 ? ivory : [0.15, 1.62, 2.05],
        3,
        (u) => (1 - u) * 0.37 * (1 - 0.097 * k),
        0.4,
      );
    }
    // Small raised scales catch the rim light even under glancing views.
    for (let i = 0; i < 23; i++)
      for (let j = 0; j < 4; j++) {
        const x = -12 + i * 1.34 + (j % 2) * 0.65,
          az = s * (0.33 + j * 0.27);
        const span = clamp((22 - x) / 14);
        jewelry.sheet(
          4,
          4,
          (u, v) =>
            body(
              x + 1.22 * u + 0.31 * sin(v * pi),
              az + (v - 0.5) * 0.29 * (1 - u * u),
              0.026 + span * 0.112 * sin(pi * u) * sin(pi * v),
            ),
          (u) => mix(abyss, [0.145, 0.31, 0.42], u * u),
          2,
        );
      }
  }
  // Dorsal crown, tapering to the small bony ridges on the tail.
  for (let i = 0; i < 14; i++) {
    const x = -9.63 + 2.28 * i,
      h = (1 - i / 16) * (i === 0 ? 4.73 : 3.2);
    const root = body(x, 0, -0.22),
      tip = root.clone().add(vec(2.26, h, 0.02));
    shell.tube(
      [root, root.clone().add(vec(0.57, h * 0.71, 0)), tip],
      (u) => (0.11 + h * 0.17) * (1 - u) + 0.022,
      (u) => mix(abyss, ivory, u * u),
      2,
      0,
      0,
      8,
      6,
    );
  }
  const hide = shell.build("Organic skin", opaque);
  const trim = jewelry.build("Scales and gilding", opaque);
  const tail = ribbons.build("Aftercurrent", glow);
  const right = vec(),
    forward = vec(),
    up = vec(),
    origin = vec(),
    along = vec(),
    side = vec(),
    normal = vec(0, 1, 0);
  const roll = new T.Matrix4(),
    portraitAnchor = vec();
  let tick = 0,
    lastMode = "",
    distance = 0;
  function orient(yaw, bank, tilt) {
    along.copy(right).multiplyScalar(cos(yaw)).addScaledVector(forward, sin(yaw));
    side.crossVectors(along, up).normalize();
    roll.makeBasis(along, up, side);
    group.quaternion.setFromRotationMatrix(roll);
    group.rotateZ(tilt);
    group.rotateX(bank);
  }
  function frame(x, y, width) {
    const span = 2 * Math.tan((t.fov * pi) / 360);
    const depth = 51 / (width * span);
    forward.set(0, 0, -1).applyQuaternion(t.quaternion);
    right.set(1, 0, 0).applyQuaternion(t.quaternion);
    up.set(0, 1, 0).applyQuaternion(t.quaternion);
    origin
      .copy(t.position)
      .addScaledVector(forward, depth)
      .addScaledVector(right, (x - 0.5) * span * t.aspect * depth)
      .addScaledVector(up, (0.5 - y) * span * depth);
  }
  function update(play, dt, time) {
    const mode = d === "title" ? "opening" : realm.active ? "patrol" : "hidden";
    if (mode === "hidden") {
      group.visible = false;
      lastMode = mode;
      return;
    }
    const begin = mode !== lastMode;
    if (begin) tick = 0;
    else if (play || mode === "opening") tick += dt * (typeof bo !== "undefined" && bo ? 0.19 : 1);
    phase.value = tick;
    const tall = t.aspect < 0.85;
    if (mode === "opening") {
      const wide = t.aspect > 1.36;
      // Keep the upper atmosphere free of the menu and the dark solar disc.
      if (tall) frame(0.448, 0.156, Math.min(0.325, t.aspect * 0.606));
      else if (wide) frame(0.816, 0.252, Math.min(0.42, t.aspect * 0.234));
      else frame(0.235, 0.158, Math.min(0.334, t.aspect * 0.327));
      group.position
        .copy(origin)
        .addScaledVector(right, -sin(tick * 0.23) * 4.9)
        .addScaledVector(forward, cos(tick * 0.23) * 4)
        .addScaledVector(up, 1.22 * sin(tick * 0.52));
      orient(
        0.35 + 0.21 * sin(tick * 0.23),
        0.63 + 0.15 * sin(tick * 0.64),
        0.072 + 0.07 * sin(tick * 0.47),
      );
    } else {
      if (begin) {
        if (tall) frame(0.61, 0.19, Math.min(0.278, t.aspect * 0.49));
        else frame(0.3, 0.244, Math.min(0.344, t.aspect * 0.191));
        portraitAnchor.copy(origin);
        // From here on the camera can orbit freely. The creature remains at
        // world coordinates, flying the same course even when out of sight.
        up.copy(normal);
        right.y = 0;
        right.normalize();
        forward.crossVectors(up, right).normalize();
      }
      const a = tick * 0.095 - 0.34;
      group.position
        .copy(portraitAnchor)
        .addScaledVector(right, -149 * (sin(a) + sin(0.34)))
        .addScaledVector(forward, 112 * (cos(0.34) - cos(a)));
      group.position.y += 10 * sin(tick * 0.35) + 11 * (1 - cos(tick * 0.095));
      orient(
        Math.atan2(-112 * sin(a), 149 * cos(a)),
        0.64 + 0.19 * sin(tick * 0.91),
        0.13 * cos(tick * 0.42),
      );
    }
    lastMode = mode;
    distance = t.position.distanceTo(group.position);
    group.visible = distance < 570;
    trim.visible = distance < (ri ? 202 : 286);
    tail.visible = distance < 376;
  }
  function stats() {
    return {
      visible: group.visible,
      mode: lastMode,
      x: group.position.x,
      y: group.position.y,
      z: group.position.z,
      triangles: group.visible
        ? [hide, trim, tail].reduce((n, a) => n + (a.visible ? a.geometry.index.count / 3 : 0), 0)
        : 0,
    };
  }
  return { update, stats };
})();
