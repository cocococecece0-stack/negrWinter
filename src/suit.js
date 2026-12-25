// Project the weave in bind space. Padded sections remain attached to
// the moving joints even on the wall and during a wing deployment.
const textile = A.onBeforeCompile;
A.onBeforeCompile = (shader) => {
  textile(shader);
  shader.uniforms.weave8 = { value: survey.denim_fabric.map };
  shader.uniforms.stitch8 = { value: survey.denim_fabric.normalMap };
  shader.fragmentShader =
    "uniform sampler2D weave8,stitch8;\n" +
    shader.fragmentShader
      .replace(
        "#include <roughnessmap_fragment>",
        `#include <roughnessmap_fragment>
    vec2 seamUv=vec2(courierLocal.x+.46*courierLocal.z,courierLocal.y+.15*courierLocal.z)*2.8;
    float yarn=dot(texture2D(weave8,seamUv).rgb,vec3(.25,.53,.22));
    diffuseColor.rgb*=.83+min(.94,yarn*4.);
    roughnessFactor=clamp(.64+.23*yarn,.46,.93);`,
      )
      .replace(
        "#include <normal_fragment_maps>",
        `#include <normal_fragment_maps>
    normal=normalize(normal+(texture2D(stitch8,seamUv).xyz-.5)*.19);`,
      );
};
const shell = new s.MeshStandardMaterial({ color: 0x1d3145, roughness: 0.32, metalness: 0.47 });
const rubber = new s.MeshStandardMaterial({ color: 0x131c27, roughness: 0.79 });
const amber = new s.MeshStandardMaterial({
  color: 0xffb64c,
  emissive: 0xff7421,
  emissiveIntensity: 0.75,
});
const visor = new s.MeshStandardMaterial({
  color: 0x28455a,
  roughness: 0.12,
  metalness: 0.72,
  envMapIntensity: 2.4,
});
function part(parent, geometry, material, pos, size) {
  const mesh = new s.Mesh(geometry, material);
  mesh.position.set(...pos);
  mesh.scale.set(...size);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  parent.add(mesh);
  return mesh;
}
const ball8 = new s.SphereGeometry(1, 28, 16);
const slab8 = new s.BoxGeometry();
part(r, ball8, shell, [0, 0.165, 0.003], [0.136, 0.122, 0.14]);
part(r, ball8, visor, [0, 0.124, -0.059], [0.132, 0.082, 0.106]);
part(r, ball8, rubber, [0, 0.022, -0.068], [0.11, 0.061, 0.083]);
for (const side of [-1, 1]) {
  const idx = +(side > 0);
  part(r, ball8, rubber, [side * 0.119, 0.116, 0.01], [0.027, 0.065, 0.056]);
  part(r, ball8, shell, [side * 0.133, 0.117, 0.014], [0.025, 0.05, 0.04]);
  part(r, slab8, amber, [side * 0.144, 0.123, 0.036], [0.009, 0.032, 0.007]);
  for (let d = 0; d < 3; d++)
    part(r, slab8, rubber, [side * 0.049, 0.17 + d * 0.016, 0.129 - d * 0.003], [0.038, 0.006, 0.012]);
  part(K[idx][0], ball8, shell, [side * 0.017, 0.046, 0], [0.091, 0.102, 0.103]);
  part(P[idx][1], ball8, shell, [0, -0.016, -0.059], [0.071, 0.09, 0.032]);
  part(chest, slab8, rubber, [side * 0.123, -0.091, 0.221], [0.033, 0.148, 0.036]);
  part(chest, slab8, shell, [side * 0.123, -0.049, 0.246], [0.041, 0.052, 0.017]);
  part(chest, slab8, amber, [side * 0.123, -0.042, 0.256], [0.029, 0.006, 0.006]);
}
const patch = document.createElement("canvas");
patch.width = 384;
patch.height = 192;
const ctx = patch.getContext("2d");
ctx.fillStyle = "#192933";
ctx.fillRect(0, 0, 384, 192);
ctx.fillStyle = "#efb675";
ctx.fillRect(12, 19, 14, 154);
ctx.fillStyle = "#eadac1";
ctx.font = "bold 103px monospace";
ctx.fillText("LA 07", 41, 113);
ctx.font = "bold 31px monospace";
ctx.fillText("P A C I F I C", 44, 158);
const badge = new s.CanvasTexture(patch);
badge.colorSpace = s.SRGBColorSpace;
part(
  chest,
  new s.PlaneGeometry(0.158, 0.079),
  new s.MeshStandardMaterial({ map: badge, emissiveMap: badge, emissive: 0x554439 }),
  [0, -0.094, 0.272],
  [1, 1, 1],
);
