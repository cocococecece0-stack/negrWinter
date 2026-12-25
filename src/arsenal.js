// Bake painted metalwork into one mesh per model instead of drawing each bolt.
function buildEquipment(T){
 const box=new T.BoxGeometry(),tube=new T.CylinderGeometry(1,1,1,20),sphere=new T.SphereGeometry(1,20,12);
 const material=new T.MeshStandardMaterial({vertexColors:true,metalness:.54,roughness:.37});
 const iron=0x314350,shadow=0x121b25,trim=0x9fa9a9,brass=0xd48b4d,sand=0x89735b;
 function bake(paint){
   const p=[],n=[],c=[],ix=[],uv=[],temp=new T.Object3D(),vec=new T.Vector3();
   function add(geometry,color,x,y,z,a,b,d,rx=0,ry=0,rz=0){
     temp.position.set(x,y,z);temp.scale.set(a,b,d);temp.rotation.set(rx,ry,rz);temp.updateMatrix();
     const normal=new T.Matrix3().getNormalMatrix(temp.matrix),offset=p.length/3,rgb=new T.Color(color);
     for(let j=0;j<geometry.attributes.position.count;j++){
       p.push(...vec.fromBufferAttribute(geometry.attributes.position,j).applyMatrix4(temp.matrix).toArray());
       n.push(...vec.fromBufferAttribute(geometry.attributes.normal,j).applyNormalMatrix(normal).toArray());
       c.push(rgb.r,rgb.g,rgb.b);uv.push(geometry.attributes.uv.getX(j),geometry.attributes.uv.getY(j));
     }
     for(const j of geometry.index.array)ix.push(j+offset);
   }
   paint((...a)=>add(box,...a),(color,z,length,radius,y=0,x=0)=>add(tube,color,x,y,z,radius,length,radius,Math.PI/2),add);
   const geo=new T.BufferGeometry();
   for(const [name,arr,count] of [['position',p,3],['normal',n,3],['color',c,3],['uv',uv,2]])geo.setAttribute(name,new T.Float32BufferAttribute(arr,count));
   geo.setIndex(ix);
   const mesh=new T.Mesh(geo,material);mesh.castShadow=mesh.receiveShadow=true;return mesh;
 }
 const launcher=bake((b,c,add)=>{
   c(iron,0,1.09,.061); c(shadow,.47,.23,.077);c(brass,.55,.028,.084);
   c(sand,.218,.333,.072);
   for(let j=0;j<13;j++)c(j%3?shadow:sand,.075+j*.025,.009,.074);
   for(let j=0;j<6;j++)c(j%2?iron:trim,-.52+j*.065,.021,.067);
   add(tube,0x64714e,0,0,-.681,.009,.305,.089,-Math.PI/2);
   c(shadow,-.539,.048,.091);
   b(iron,0,-.065,-.03,.074,.088,.3);b(shadow,0,-.154,-.117,.059,.129,.078,-.19);
   b(shadow,0,-.114,-.23,.065,.105,.072,.13);
   b(iron,.042,.067,-.16,.04,.086,.07);c(shadow,-.16,.206,.034,.123,.042);
   c(brass,-.24,.016,.036,.123,.042);c(0x45e4ee,-.053,.008,.027,.123,.042);
 });
 const rifle=bake((b,c)=>{
   b(iron,0,0,-.1,.092,.118,.36);b(shadow,0,-.012,.143,.062,.068,.19);
   b(iron,0,-.029,.228,.072,.143,.049);
   b(shadow,0,-.117,-.069,.054,.135,.08,-.29);
   b(sand,0,-.107,-.211,.062,.17,.106,.13);b(brass,0,-.197,-.224,.068,.023,.109,.13);
   c(shadow,-.421,.34,.026);c(iron,-.594,.097,.042);
   for(let j=0;j<9;j++)b(j===3?brass:iron,0,0,-.28-j*.024,.08,.085,.018);
   for(let j=0;j<13;j++)b(trim,0,.065,-.252+j*.026,.054,.012,.012);
   c(iron,-.086,.124,.045,.107);c(0x46d4fb,-.02,.012,.036,.107);
 });
 const craft=bake((b,c,add)=>{
   add(sphere,iron,0,0,0,.67,.38,.73);b(shadow,0,-.13,-.35,.92,.25,.68);
   for(const dx of [-1,1])for(const dz of [-1,1]){
      b(sand,.46*dx,0,.43*dz,.83,.102,.136,0,-dx*dz*.81);
      add(tube,shadow,.86*dx,.07,.81*dz,.395,.087,.395);
      add(tube,iron,.86*dx,.127,.81*dz,.34,.023,.34);
      add(tube,brass,.86*dx,.14,.81*dz,.105,.09,.105);
   }
   c(trim,-.72,.16,.166,-.074);c(shadow,-.82,.09,.14,-.074);
 });
 const engineLight=new T.MeshBasicMaterial({color:new T.Color(4,.13,.028)});
 const eye=new T.Mesh(sphere,engineLight);eye.scale.set(.11,.088,.04);eye.position.set(0,-.07,-.871);craft.add(eye);
 for(const dx of [-1,1]){
   const line=new T.Mesh(box,engineLight);line.scale.set(.44,.04,.047);line.position.set(dx*.86,.099,-1.13);craft.add(line);
 }
 return {launcher,rifle,craft};
}
