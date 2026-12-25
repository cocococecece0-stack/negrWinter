// Free mode runs alongside the story. Only map geometry and web anchors
// are shared. Leaving restores the original batches, paths and collision.
const combat=(()=>{
 const T=Ti,scene=e,camera=t,city=i,hero=O.rig;
 const v3=(...a)=>new T.Vector3(...a),clamp=T.MathUtils.clamp;
 const root=new T.Group();scene.add(root);
 const equip=buildEquipment(T),weapons=[equip.launcher,equip.rifle],gun=new T.Group();
 gun.add(...weapons);root.add(gun);
 const hud=document.createElement('div');
 hud.id='combat8';
 hud.innerHTML=`<section class="rank8"><div><strong id="rank8"></strong><span id="points8"></span></div><meter min="0" max="100" id="xp8"></meter><div class="health8">ЩИТ <i><em></em></i><b>100</b></div></section>
 <div id="mark8"><i></i><span></span></div><div id="target8"></div><div id="damage8"></div>
 <div id="rack8"><button id="select8" aria-label="Сменить оружие"><svg width="50" height="26" viewBox="0 0 60 30" fill="currentColor"><path d="M2 9h7v2h5V8h17v2h11L55 7l3 6-3 7-13-3H29l-4 9h-5l1-9h-7v4h-4v-5H2zM16 4h11v3H16z"/></svg><div><b></b><small></small></div></button>
 <button id="fire8" aria-label="Огонь"><svg width="32" height="32" viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="2"><circle cx="16" cy="16" r="11"/><circle cx="16" cy="16" r="3"/><path d="M16 0v9m0 14v9M0 16h9m14 0h9"/></svg></button></div>
 <div id="keys8">ЛКМ / F · огонь　 1 / 2 · оружие　 R · паутина　 C · вид　 B · сюжет</div>`;
 document.body.append(hud);
 const $8=id=>hud.querySelector(id);
 let weapon=0,held=false,queued=false,cd=0,recoil=0,hurt=0,shake=0,time=0,earned=0,shield=100,regen=0,wave=1,waiting=0,kills=0,hits=0;
 const hp=new Map(),marks=[],projectiles=[],drones=[],clouds=[],debris=[],ruins=[];
 const forward=v3(),right=v3(),up=v3(),tmp=v3(),dir=v3(),reticle=$8('#mark8'),target=$8('#target8'),fire=$8('#fire8');
 let lastHit=null,streak=0;
 try{earned=clamp(parseInt(localStorage.getItem('nw8.score'))||0,0,9999999)}catch{}
 const level=()=>1+Math.min(19,Math.floor(earned/100));
 const save=amount=>{
   const old=level();earned+=amount;
   try{localStorage.setItem('nw8.score',earned)}catch{}
   X.toast((level()>old?'Уровень '+level()+' · урон повышен  ':'')+'+'+amount+' XP');
 };
 function select(w){weapon=w;weapons.forEach((a,j)=>a.visible=j===w);$8('#select8 b').textContent=w?'Карабин':'РПГ';}
 select(0);
 function stop(){held=queued=false}
 fire.addEventListener('pointerdown',ev=>{ev.preventDefault();fire.setPointerCapture(ev.pointerId);held=queued=true});
 for(const evt of ['pointercancel','pointerup','lostpointercapture'])fire.addEventListener(evt,()=>held=false);
 $8('#select8').onclick=()=>select(1-weapon);
 yi.addEventListener('pointerdown',ev=>{if(H&&d==='play'&&ev.button===0&&ev.pointerType==='mouse')held=queued=true});
 window.addEventListener('pointerup',ev=>{if(ev.pointerType==='mouse')held=false});
 window.addEventListener('blur',stop);
 window.addEventListener('keydown',ev=>{
   if(!H||d!=='play'||X.mapOpen()||ev.repeat)return;
   if(ev.code==='Digit1'||ev.code==='Digit2')select(+(ev.code==='Digit2'));
   if(ev.code==='KeyF')queued=true;
 });
 // Reuse small geometry and materials. No per-particle shader programs.
 const unit=new T.BoxGeometry(),orb=new T.SphereGeometry(1,10,8);
 const warm=new T.MeshBasicMaterial({color:new T.Color(6,1.8,.27)});
 const hot=new T.MeshBasicMaterial({color:new T.Color(3,.04,.02)});
 const flash=new T.PointLight(0xff882a,0,24,2);root.add(flash);
 const concrete=new T.MeshStandardMaterial({...survey.cracked_concrete_wall,roughness:.84});
 const metal=new T.MeshStandardMaterial({...survey.blue_metal_plate,roughness:.48,metalness:.47});
 const glass=new T.MeshStandardMaterial({color:0x52748f,metalness:.61,roughness:.15});
 const crater=new T.MeshStandardMaterial({color:0x241d1b,roughness:.91});
 const smoke=document.createElement('canvas');smoke.width=smoke.height=128;
 const brush=smoke.getContext('2d');
 for(let q=0;q<64;q++){
   const a=q*2.4,r=41*Math.sqrt(q/64),x=64+Math.cos(a)*r,y=64+Math.sin(a)*r;
   const grad=brush.createRadialGradient(x,y,1,x,y,14+Math.random()*12);
   grad.addColorStop(0,'rgba(255,255,255,.31)');grad.addColorStop(1,'rgba(255,255,255,0)');
   brush.fillStyle=grad;brush.fillRect(0,0,128,128);
 }
 const fogMap=new T.CanvasTexture(smoke);
 function dust(point,size,life,lit=false){
   if(clouds.length>=(ri?46:84))return;
   const material=new T.SpriteMaterial({map:fogMap,color:lit?0xffa326:0x887972,blending:lit?T.AdditiveBlending:T.NormalBlending,transparent:true,depthWrite:false,rotation:Math.random()*6});
   const mesh=new T.Sprite(material);mesh.position.copy(point);root.add(mesh);
   clouds.push({mesh,size,life,ttl:life,lit});
 }
 function rumble(low){
   if(!ge||p)return;
   const ac=ge.ctx,start=ac.currentTime,osc=ac.createOscillator(),gain=ac.createGain();
   osc.type=low?'triangle':'sawtooth';osc.frequency.setValueAtTime(low?145:830,start);
   const end=start+(low?.48:.11);
   osc.frequency.exponentialRampToValueAtTime(low?23:88,end);
   gain.gain.setValueAtTime(low?.52:.09,start);gain.gain.exponentialRampToValueAtTime(.001,end);
   osc.connect(gain).connect(ge.master);osc.start();osc.stop(end);
 }
 function spark(point,power){
   flash.position.copy(point);flash.position.addScaledVector(forward,-1.4);flash.intensity=power*150;
   shake=Math.max(shake,Math.min(1,36/Math.max(1,G.distanceTo(point)))*power*.24);
   dust(point,3.1*power,.31,true);dust(point,4*power,1.7);
   rumble(power>1);
   for(let a=0;a<Math.ceil(6*power)&&debris.length<95;a++){
     const mesh=new T.Mesh(unit,a%3?warm:glass);mesh.position.copy(point);mesh.scale.set(.039,.045,.19);root.add(mesh);
     const velocity=v3(Math.random()-.5,Math.random()*.88,Math.random()-.5).multiplyScalar(17);
     mesh.lookAt(tmp.copy(point).add(velocity));debris.push({mesh,velocity,ttl:.25+Math.random()*.69});
   }
 }
 function removeBatch(batch){root.remove(batch);batch.dispose()}
 // A staged implosion. Upper floors keep their silhouette for a moment
 // as lower floors give way, then panels separate, tumble and settle.
 function collapse(block){
   if(!city.collapse(block.id))return;
   if(O.onWall||O.onRoof){if(O.getState().wallId===block.id)O.release()}
   marks.filter(a=>a.owner===block.id).forEach(a=>root.remove(a.mesh));
   const floorCount=clamp(Math.ceil(block.height/4.6),4,ri?13:20);
   const step=block.height/floorCount, dummy=new T.Object3D(),parts=[];
   const batches=[concrete,glass,metal].map(mat=>{
     const pack=new T.InstancedMesh(unit,mat,floorCount*16);
     pack.frustumCulled=false;pack.receiveShadow=true;pack.count=0;root.add(pack);return pack;
   });
   for(let floor=0;floor<floorCount;floor++){
     const fit=1-.27*Math.pow(floor/floorCount,2),width=block.width*fit,depth=block.depth*fit;
     for(let j=0;j<16;j++){
       const edge=j>>2,along=(j%4-1.5)*.25,side=edge%2?1:-1;
       const sx=edge<2?width/4:1,sz=edge<2?1:depth/4;
       const y=(floor+.5)*step;
       const origin=v3(block.x+(edge<2?along*width:side*(width/2-.5)),block.y+y,block.z+(edge<2?side*(depth/2-.5):along*depth));
       const index=floor%3===0?0:j%4===2?2:1;
       const batch=batches[index],id=batch.count++;
       const size=v3(sx,step-.1,sz);
       const turn=v3(Math.random()-.5,Math.random()-.5,Math.random()-.5).multiplyScalar(1.7);
       const drift=v3((block.x-origin.x)*.23+Math.random()*3-1.5,0,(block.z-origin.z)*.23+Math.random()*3-1.5);
       const endY=block.y+.04+Math.random()*.53;
       dummy.position.copy(origin);dummy.scale.copy(size);dummy.updateMatrix();batch.setMatrixAt(id,dummy.matrix);
       batch.setColorAt(id,new T.Color(block.color).lerp(new T.Color(0xffffff),Math.random()*.48));
       parts.push({origin,batch,id,size,drift,turn,delay:floor*.026+Math.random()*.18,endY,fallen:false});
     }
   }
   ruins.push({block,parts,batches,age:0,dummy,done:false});
   spark(v3(block.x,block.y+3,block.z),4);
 }
 function settle(dt){
   for(const event of ruins){
     if(event.done)continue;
     event.age+=dt;event.done=true;
     const {dummy,block}=event;
     for(const part of event.parts){
       if(part.fallen)continue;
       event.done=false;
       const age=Math.max(0,event.age-part.delay);
       const progress=clamp(age/Math.sqrt((part.origin.y-part.endY)/14),0,1);
       dummy.position.copy(part.origin).addScaledVector(part.drift,age);
       dummy.position.y=Math.max(part.endY,part.origin.y-14*age*age);
       dummy.rotation.set(part.turn.x*age,part.turn.y*age,part.turn.z*age);
       dummy.scale.copy(part.size).multiplyScalar(1-.6*progress*progress);
       if(progress>=1){
         part.fallen=true;
         dummy.scale.y=.18+Math.random()*.36;dummy.rotation.x*=.15;dummy.rotation.z*=.15;
         if(part.id%7===0)dust(dummy.position,6+Math.random()*6,2.6);
       }
       dummy.updateMatrix();part.batch.setMatrixAt(part.id,dummy.matrix);
     }
     for(const batch of event.batches)batch.instanceMatrix.needsUpdate=true;
     if(event.done)event.parts.length=0;
   }
 }
 function spawn(){
   for(let index=0;index<Math.min(6,2+wave);index++){
     const mesh=equip.craft.clone(),home=[[192,280],[170,254],[220,298],[197,330],[266,280],[170,314]][index];
     root.add(mesh);mesh.position.set(home[0],9+index,home[1]);drones.push({mesh,home,hp:72+Math.min(42,6*wave),phase:index*1.73,cool:4+index*1.3});
   }
 }
 function trace(origin,aim,range,detect=true){
   let nearest=range,drone=null;
   for(const bot of detect?drones:[]){
     tmp.subVectors(bot.mesh.position,origin);const dist=tmp.dot(aim);
     if(dist>0&&dist<nearest&&tmp.lengthSq()-dist*dist<2.12){nearest=dist;drone=bot}
   }
   const pt=v3();
   for(let j=0;j<=nearest;j+=.68){
     pt.copy(origin).addScaledVector(aim,j);
     const building=city.hitStructure(pt.x,pt.y,pt.z,.21);
     if(building||pt.y<Re(pt.x,pt.z))return{building,pt};
   }
   return {pt:pt.copy(origin).addScaledVector(aim,nearest),drone};
 }
 function impact(point,hit,kind){
   const rocket=kind===0,amount=(rocket?94:19)*(1+.055*(level()-1));
   spark(point,rocket?1.9:.45);hits++;
   for(let j=drones.length-1;j>=0;j--){
     const bot=drones[j];
     if(bot!==hit.drone&&(!rocket||point.distanceTo(bot.mesh.position)>6))continue;
     bot.hp-=amount;
     if(bot.hp<=0){root.remove(bot.mesh);drones.splice(j,1);kills++;save(45);if(!drones.length)waiting=4}
   }
   const b=hit.building;
   if(!b?.active)return;
   hp.set(b.id,(hp.get(b.id)??(108+b.height*.71))-amount);
   if(hp.get(b.id)<=0){collapse(b);save(65);return}
   const mark=new T.Mesh(orb,crater);mark.position.copy(point);mark.scale.setScalar(rocket?1.52:.34);root.add(mark);marks.push({mesh:mark,owner:b.id});
   if(marks.length>32)root.remove(marks.shift().mesh);
 }
 function shoot(hit){
   cd=(weapon?.135:1.32)/(1+.019*(level()-1));recoil=1;rumble(!weapon);
   const pos=G.clone().addScaledVector(right,.31).addScaledVector(forward,.83);pos.y-=.21;
   const mesh=new T.Mesh(orb,warm);mesh.scale.set(.057,.057,weapon?.82:.48);mesh.position.copy(pos);mesh.lookAt(hit.pt);root.add(mesh);
   projectiles.push({mesh,hit,kind:weapon,trail:0});
 }
 function restore(){
   if(ruins.length){
     const safe=G.clone(),inside=ruins.some(({block:b})=>Math.abs(safe.x-b.x)<b.width/2+1&&Math.abs(safe.z-b.z)<b.depth/2+1);
     if(l.occupied&&ruins.some(({block:b})=>Math.abs(l.position.x-b.x)<b.width/2+3&&Math.abs(l.position.z-b.z)<b.depth/2+3))l.reset();
     city.restoreStructures();if(inside)I(Q.x,Q.z,K,P);
     else if(O.active||O.onRoof||O.onWall)O.reset();
   }
   for(const a of ruins)a.batches.forEach(removeBatch);
   for(const list of [drones,clouds,debris,marks,projectiles]){
     for(const item of list){root.remove(item.mesh);if(list===clouds)item.mesh.material.dispose()}
     list.length=0;
   }
   ruins.length=0;hp.clear();stop();cd=recoil=hurt=shake=waiting=regen=streak=0;flash.intensity=0;wave=1;shield=100;
   if(H)spawn();
 }
 function prepare(play,dt){
   const armed=H&&!l.occupied&&!O.airborne&&!O.onWall&&!J.state.inside;
   hero.userData.armed=armed;hero.userData.pitch=j;
   if(!play||!armed)stop();
   const fov=(t.aspect<.8?80:64)+(!bo&&O.airborne?Math.min(12,O.getState().speed*.4):0);
   if(d==='play'&&Math.abs(fov-t.fov)>.02){t.fov+=(fov-t.fov)*$a(5,dt);t.updateProjectionMatrix()}
 }
 function update(play,dt,sky){
   const alive=H&&play;
   hud.hidden=!alive;root.visible=H;
   if(!H)return;
   if(!play)return;
   time+=dt;cd=Math.max(0,cd-dt);recoil*=Math.exp(-14*dt);shake*=Math.exp(-6*dt);hurt*=Math.exp(-3*dt);flash.intensity*=Math.exp(-10*dt);
   camera.getWorldDirection(forward);right.set(1,0,0).applyQuaternion(camera.quaternion);up.crossVectors(right,forward);
   if(!bo&&shake>.001)camera.rotateZ(Math.sin(time*64)*shake*.027);
   if(!bo&&recoil>.001)camera.rotateX(recoil*.026);
   const armed=hero.userData.armed;
   gun.visible=armed;hud.classList.toggle('air8',!armed);
   if(armed){
     gun.quaternion.copy(camera.quaternion);
     gun.position.copy(G).addScaledVector(right,Me?.183:.27).addScaledVector(up,Me?-.193:-.226).addScaledVector(forward,(Me?.68:weapon?.38:.11)-recoil*.088);
     gun.scale.setScalar(Me?.72:1);
     const hit=trace(camera.position,forward,170);
     lastHit=hit.building?.id??null;
     reticle.classList.toggle('locked',!!(hit.building||hit.drone));
     target.textContent=hit.drone?'ДРОН  /  '+Math.ceil(hit.drone.hp):hit.building?hit.building.name+'  ·  '+Math.ceil(hp.get(lastHit)??(108+hit.building.height*.71))+' HP':'';
     if(cd<=0&&(held||queued||k.has('KeyF'))){queued=false;shoot(hit)}
   }
   for(let j=projectiles.length-1;j>=0;j--){
     const q=projectiles[j],pos=q.mesh.position,delta=dir.subVectors(q.hit.pt,pos);
     const step=(q.kind?244:69)*dt;
     if(delta.length()<=step){impact(q.hit.pt,q.hit,q.kind);root.remove(q.mesh);projectiles.splice(j,1)}
     else{
       pos.addScaledVector(delta.normalize(),step);
       if(!q.kind&&(q.trail-=dt)<=0){dust(pos,.85,.35);q.trail=.033}
     }
   }
   for(let j=clouds.length-1;j>=0;j--){
     const q=clouds[j],frac=1-(q.ttl-=dt)/q.life;
     if(frac>=1){root.remove(q.mesh);q.mesh.material.dispose();clouds.splice(j,1);continue}
     q.mesh.scale.setScalar(q.size*(.34+frac));q.mesh.material.opacity=(1-frac)*(q.lit?1:.67);
     q.mesh.position.y+=dt*(q.lit?.8:1.9);q.mesh.position.x+=dt*sky.wind*.17;
   }
   for(let j=debris.length-1;j>=0;j--){
     const q=debris[j];q.velocity.y-=18*dt;q.mesh.position.addScaledVector(q.velocity,dt);
     if((q.ttl-=dt)<0){root.remove(q.mesh);debris.splice(j,1)}
   }
   settle(dt);
   if(waiting>0&&(waiting-=dt)<=0){wave++;spawn();X.toast('Волна '+wave)}
   regen-=dt;if(regen<=0)shield=Math.min(100,shield+dt*6);
   for(const bot of drones){
     const phase=time*.76+bot.phase,mesh=bot.mesh;
     mesh.position.set(bot.home[0]+Math.cos(phase)*3,9+Math.sin(phase*1.3)*1.7,bot.home[1]+Math.sin(phase)*3);
     mesh.lookAt(G);mesh.rotateY(Math.PI);mesh.rotateZ(Math.cos(phase)*.11);
     const dist=G.distanceTo(mesh.position);
     if((bot.cool-=dt)<0&&dist<43&&!l.occupied){
       bot.cool=4.2+Math.random()*2;
       if(trace(mesh.position,dir.subVectors(G,mesh.position).normalize(),dist,false).building)continue;
       const ray=new T.Mesh(unit,hot);ray.position.lerpVectors(mesh.position,G,.5);ray.lookAt(G);ray.scale.set(.018,.018,dist);root.add(ray);
       debris.push({mesh:ray,velocity:v3(),ttl:.1});
       hurt=.82;regen=3;shield-=O.airborne?3:9+Math.min(7,wave);
       if(shield<=0){shield=100;I(170,280,-.87,.41);X.toast('Щит восстановлен · возврат в Downtown');bot.cool=7}
     }
   }
   const swing=O.getState();
   if(swing.chain>streak)save(10);streak=swing.chain;
   $8('#damage8').style.opacity=hurt;
   $8('#rank8').textContent='УР. '+level()+'  /  ВОЛНА '+wave;
   $8('#points8').textContent=earned+' XP';
   $8('#xp8').value=earned%100;
   $8('.health8 em').style.width=shield+'%';$8('.health8 b').textContent=Math.ceil(shield);
   $8('#select8 small').textContent=cd>.16?cd.toFixed(1)+' с':'Готово  ⇄';
 }
 function weather(){
   weatherLock=!weatherLock;
   document.getElementById('sky8').textContent=weatherLock?'Фиксированная':'Авто';
 }
 function mode(on){
   restore();document.getElementById('reset8').hidden=!on;
   hero.userData.armed=false;root.visible=on;hud.hidden=true;
 }
 mode(false);
 return {prepare,update,restore,mode,weather,start(){I(170,280,-.87,.41);select(0);X.toast('РПГ · два попадания по фасаду')},
 stats:()=>({weapon,shield,earned,level:level(),kills,hits,buildings:ruins.length,drones:drones.length,wave,target:lastHit,weatherLock})};
})();
