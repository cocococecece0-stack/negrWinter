from playwright.sync_api import sync_playwright
from pathlib import Path
import sys
with sync_playwright() as w:
 b=w.chromium.launch(executable_path='/usr/bin/chromium',args=['--no-sandbox','--enable-unsafe-swiftshader','--disable-dev-shm-usage'])
 p=b.new_page(viewport={'width':390,'height':844},device_scale_factor=3,has_touch=True)
 p.on('console',lambda m:print(m.type,m.text[:600],flush=True) if m.type in ['error','warning'] else None)
 p.on('pageerror',lambda e: print('Error',e.stack[:850],flush=True))
 p.set_default_timeout(180000)
 p.add_init_script('''window.framesQ=[];window.requestAnimationFrame=fn=>framesQ.push(fn);
 window.go=(n=1,dt=17)=>{window.now=window.now||performance.now();for(let i=0;i<n;i++)framesQ.splice(0).forEach(f=>f(now+=dt));return __negrWinter.getState()}''')
 sys.path.insert(0,'.');from build import bundle;html=bundle().replace('__MODELS__',Path('assets/models.json').read_text()).replace('__TEXTURES__','Object.fromEntries("fire_hydrant painted_wooden_bench metal_trash_can concrete_road_barrier coast_rocks_03 grey_plaster white_sandstone_bricks asphalt_02 cobblestone_floor_03 denim_fabric blue_metal_plate concrete_tile_facade cracked_concrete_wall".split(" ").map(k=>[k,{}]))').replace('const loader = new T.TextureLoader();','for (const name of Object.keys(files)) survey[name]={map:new T.Texture(),normalMap:new T.Texture()};return; const loader = new T.TextureLoader();').replace('let e = new io(),\n      t = new Pn(62','s.render=()=>{};let e = new io(),\n      t = new Pn(62').replace('    function Oe(W) {\n      requestAnimationFrame(Oe);','window.test={I,ye,t,e,l,O,i,combat}; function Oe(W) {\n      requestAnimationFrame(Oe);')
 h=Path('src/shell.html').read_text().replace('/*@style*/',Path('src/storm.css').read_text()).split('<script>')[0]+'<script>'+html+'</script></body></html>'
 from serve_game import game_page
 with game_page(h.encode()) as url:p.goto(url)
 def act(a):p.evaluate('a=>document.querySelector(\'[data-act="\'+a+\'"]\').click()',a)
 def tick(n=1,d=17):
  s=p.evaluate(f'go({n},{d})')
  print(s['quality'],s['mode'],s['pipeline']['internalWidth'],s['pipeline']['internalHeight'],s['heroBones'],s['camera']['mode'],s['frameErrors'],round(s['yaw'],3),round(s['heroYaw'],3),s['position'],flush=True)
  assert s['frameErrors']==0 and s['heroBones']==17
  return s
 tick()
 act("arena");s=tick(5)
 print('INIT',s['combat'])
 p.keyboard.down('f');s=tick(95,33);p.keyboard.up('f');print('HIT',s['combat']);assert s['combat']['buildings']==1 and s['combat']['earned']==65
 s=tick(160,33)
 print('FELL',s['combat'])
 p.keyboard.press('2');s=tick(2);assert s['combat']['weapon']==1
 p.keyboard.down('f');s=tick(45,23);p.keyboard.up('f');print('RIFLE',s['combat'])
 # Restoring the city while standing on a cleared lot moves the player to safety.
 p.evaluate('letBlock=>{const b=test.i.structures[letBlock];test.I(b.x,b.z,0)}',4)
 act('pause');act('sky');assert tick()['combat']['weatherLock'];act('sky');act('rebuild');s=tick(5);print('RESTORE',s['combat']);assert not s['combat']['buildings'] and s['position']['x']==170
 p.evaluate('test.I(170,280,-1.24)');p.keyboard.down('r')
 for step in range(9):
  s=tick(38);sw=s['swing'];assert sw['altitude']>2;print('SWING',sw['lastReason'],sw['chain'],sw['speed'],sw['altitude'],sw['anchor'])
 assert sw['chain']>=2
 # Remove the currently attached tower and confirm the rope releases.
 p.evaluate('id=>test.i.collapse(id)',sw['anchor']['structureId'])
 assert tick()['swing']['anchor'] is None
 p.evaluate('test.i.restoreStructures()')
 p.keyboard.up('r');s=tick(185)
 act("map");act("travel-roof");s=tick(12)
 assert s['swing']['onRoof']
 p.evaluate('''()=>{const {x,y,z}=__negrWinter.getState().position;const tower=test.i.hitStructure(x,y-1.8,z,.3);test.i.collapse(tower.id)}''')
 s=tick(15);assert s['swing']['airborne'] and not s['swing']['onRoof']
 p.evaluate('test.i.restoreStructures();test.I(170,280,-1.24)')
 act('sandbox')
 act('start')
 s=tick(130,100)
 assert s['pipeline']['internalHeight']==2532
 p.keyboard.down('d');s=tick(56);p.keyboard.up('d');s=tick(90)
 assert abs(s['yaw']-s['heroYaw'])<.03
 p.evaluate('test.ye(360,20,.004)');s=tick(15)
 assert abs(s['yaw']-s['heroYaw'])>1.3
 s=tick(190)
 assert abs(s['yaw']-s['heroYaw'])<.04
 p.keyboard.down('Space');tick(8);p.keyboard.up('Space');tick(100)
 for profile in ['Ultra','Balanced','Performance','Sharp']:
  act('quality');s=tick(85,95);assert s['quality']==profile
  if profile in ['Ultra','Sharp']:assert s['pipeline']['internalHeight']==2532 and s['pipeline']['dynamicScale']==1
 act('pause');act('follow');assert not tick()['autoCamera'];act('follow');assert tick()['autoCamera'];act('pause')
 p.evaluate('test.I(-314,124,1.5)');s=tick(10);print(s['city'])
 p.evaluate('test.I(170,280,-1.24)');p.keyboard.down('r');s=tick(32);print(s['swing']);p.keyboard.up('r');tick(400)
 act("sandbox");tick(5);act("map");act("travel-coast");s=tick(10);assert s["position"]["x"]< -310
 p.evaluate("test.l.enter()");p.keyboard.down("w");s=tick(55);p.keyboard.down("a");s=tick(42);p.keyboard.up("a");p.keyboard.up("w");p.evaluate("test.ye(220,30,.003)");tick(4);p.keyboard.down("w");s=tick(185);p.keyboard.up("w");act("camera");tick(14)
 print('ok',flush=True)
 b.close()
