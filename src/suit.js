// Project the weave in bind space. Padded sections remain attached to
// the moving joints even on the wall and during a wing deployment.
const textile=A.onBeforeCompile;
A.onBeforeCompile=shader=>{
  textile(shader);
  shader.uniforms.weave8={value:survey.denim_fabric.map};
  shader.uniforms.stitch8={value:survey.denim_fabric.normalMap};
  shader.fragmentShader='uniform sampler2D weave8,stitch8;\n'+shader.fragmentShader.replace(
    '#include <roughnessmap_fragment>',`#include <roughnessmap_fragment>
    vec2 seamUv=vec2(courierLocal.x+.46*courierLocal.z,courierLocal.y+.15*courierLocal.z)*2.8;
    float yarn=dot(texture2D(weave8,seamUv).rgb,vec3(.25,.53,.22));
    diffuseColor.rgb*=.83+min(.94,yarn*4.);
    roughnessFactor=clamp(.64+.23*yarn,.46,.93);`).replace('#include <normal_fragment_maps>',`#include <normal_fragment_maps>
    normal=normalize(normal+(texture2D(stitch8,seamUv).xyz-.5)*.19);`);
};
const shell=new s.MeshStandardMaterial({color:0x1d3145,roughness:.32,metalness:.47});
const rubber=new s.MeshStandardMaterial({color:0x131c27,roughness:.79});
const amber=new s.MeshStandardMaterial({color:0xffb64c,emissive:0xff7421,emissiveIntensity:.75});
const visor=new s.MeshStandardMaterial({color:0x28455a,roughness:.12,metalness:.72,envMapIntensity:2.4});
function part(parent,geometry,material,pos,size){
 const mesh=new s.Mesh(geometry,material);
 mesh.position.set(...pos);mesh.scale.set(...size);mesh.castShadow=true;mesh.receiveShadow=true;parent.add(mesh);return mesh;
}
const ball8=new s.SphereGeometry(1,28,16);
const slab8=new s.BoxGeometry();
part(r,ball8,shell,[0,.165,.003],[.136,.122,.14]);
part(r,ball8,visor,[0,.124,-.059],[.132,.082,.106]);
part(r,ball8,rubber,[0,.022,-.068],[.11,.061,.083]);
for(const side of [-1,1]){
  const idx=+(side>0);
  part(r,ball8,rubber,[side*.119,.116,.01],[.027,.065,.056]);
  part(r,ball8,shell,[side*.133,.117,.014],[.025,.05,.04]);
  part(r,slab8,amber,[side*.144,.123,.036],[.009,.032,.007]);
  for(let d=0;d<3;d++)part(r,slab8,rubber,[side*.049,.17+d*.016,.129-d*.003],[.038,.006,.012]);
  part(K[idx][0],ball8,shell,[side*.017,.046,0],[.091,.102,.103]);
  part(P[idx][1],ball8,shell,[0,-.016,-.059],[.071,.09,.032]);
  part(chest,slab8,rubber,[side*.123,-.091,.221],[.033,.148,.036]);
  part(chest,slab8,shell,[side*.123,-.049,.246],[.041,.052,.017]);
  part(chest,slab8,amber,[side*.123,-.042,.256],[.029,.006,.006]);
}
const patch=document.createElement('canvas');patch.width=384;patch.height=192;
const ctx=patch.getContext('2d');
ctx.fillStyle='#192933';ctx.fillRect(0,0,384,192);
ctx.fillStyle='#efb675';ctx.fillRect(12,19,14,154);
ctx.fillStyle='#eadac1';ctx.font='bold 103px monospace';ctx.fillText('LA 07',41,113);
ctx.font='bold 31px monospace';ctx.fillText('P A C I F I C',44,158);
const badge=new s.CanvasTexture(patch);badge.colorSpace=s.SRGBColorSpace;
part(chest,new s.PlaneGeometry(.158,.079),new s.MeshStandardMaterial({map:badge,emissiveMap:badge,emissive:0x554439}),[0,-.094,.272],[1,1,1]);
