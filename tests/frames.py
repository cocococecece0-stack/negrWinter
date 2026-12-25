from playwright.sync_api import sync_playwright
import sys,os,time,base64
name=sys.argv[1]
mobile='mob' in sys.argv
with sync_playwright() as w:
 b=w.chromium.launch(executable_path='/usr/bin/chromium',args=['--no-sandbox','--enable-unsafe-swiftshader','--disable-dev-shm-usage'])
 p=b.new_page(viewport={'width':390,'height':844} if mobile else {'width':1152,'height':720},has_touch=mobile,device_scale_factor=3 if mobile else 1)
 p.on('console',lambda m:print(m.type,m.text[:1800],flush=True) if m.type in ['error','warning'] else None)
 p.on('pageerror',lambda e: print('Error',e.stack[:850],flush=True))
 p.set_default_timeout(180000)
 p.add_init_script('''window.framesQ=[];window.requestAnimationFrame=fn=>framesQ.push(fn);
 window.go=()=>{framesQ.splice(0).forEach(f=>f(performance.now()))}''')
 from serve_game import game_page
 with game_page(open(name+'.html','rb').read()) as url:p.goto(url)
 p.wait_for_timeout(700)
 def shot(s):
  p.evaluate("go()")
  t=p.evaluate('window.__negrWinter?.getState()')
  if t:print(s,*[t.get(k) for k in ['mode','quality','frameErrors','camera','city','pipeline']],flush=True)
  p.screenshot(path='tests/'+os.path.basename(name)+('mob' if mobile else '')+s+'.jpg',quality=94,timeout=180000)
 def act(a):p.evaluate('a=>document.querySelector(\'[data-act="\'+a+\'"]\').click()',a)
 if 'only' not in sys.argv:shot('title')
 act("arena" if "arena" in sys.argv else "start")
 shot('play')
 b.close()
