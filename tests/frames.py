"""Save real WebGL frames. In effects runs, skip rasterizing between captures."""

from pathlib import Path
import sys
from playwright.sync_api import sync_playwright
from serve_game import game_page

name = sys.argv[1]
mobile = "mob" in sys.argv
effects = "effects" in sys.argv
lands = "lands" in sys.argv
doc = Path(name + ".html").read_bytes()
if effects or lands:
    marker = b"updateScans(t.position,f),a.update(Be, it, effects(f), at),"
    assert doc.count(marker) == 1
    doc = doc.replace(marker, b"0); if(window.skipping)return; (" + marker)
errors = []


def log(message):
    if message.type == "error":
        errors.append(message.text[:600])
        print("Error", errors[-1], flush=True)


with sync_playwright() as w:
    b = w.chromium.launch(
        executable_path="/usr/bin/chromium",
        args=["--no-sandbox", "--enable-unsafe-swiftshader", "--disable-dev-shm-usage"],
    )
    p = b.new_page(
        viewport={"width": 390, "height": 844}
        if mobile
        else {"width": 1152, "height": 720},
        has_touch=mobile,
        device_scale_factor=3 if mobile else 1,
    )
    p.on("console", log)
    p.on("pageerror", lambda exc: errors.append(exc.stack[:700]))
    p.set_default_timeout(240000)
    p.add_init_script("""window.framesQ=[];window.requestAnimationFrame=fn=>framesQ.push(fn);
    window.go=(n=1,skip=false)=>{
      window.simTime=window.simTime||performance.now();window.skipping=skip;
      for(let j=0;j<n;j++)framesQ.splice(0).forEach(f=>f(window.simTime+=33));
      window.skipping=false;
    }""")
    with game_page(doc) as url:
        p.goto(url)
    p.wait_for_timeout(700)

    def shot(s):
        p.evaluate("go()")
        t = p.evaluate("window.__negrWinter?.getState()")
        if errors or not t or t["frameErrors"]:
            raise RuntimeError(errors or "Game failed")
        print(
            s,
            *[
                t.get(k)
                for k in [
                    "mode",
                    "quality",
                    "frameErrors",
                    "realm",
                    "combat",
                    "pipeline",
                ]
            ],
            flush=True,
        )
        file = Path("tests") / (
            Path(name).name + ("mob" if mobile else "") + s + ".jpg"
        )
        p.screenshot(path=str(file), quality=94, timeout=240000)
        assert not errors, errors
        return t

    def act(a):
        p.evaluate("""a=>document.querySelector('[data-act="'+a+'"]').click()""", a)

    if "only" not in sys.argv and not effects and not lands:
        shot("title")
    act(
        "rift"
        if effects or lands or "rift" in sys.argv
        else "arena"
        if "arena" in sys.argv
        else "start"
    )
    if lands:
        p.evaluate("go(8,true)")
        p.keyboard.press("f")
        p.evaluate("go(100,true)")
        p.keyboard.press("4")
        p.evaluate("go(3,true)")
        p.keyboard.press("f")
        p.evaluate("go(110,true)")
        for index in range(4):
            act("map")
            p.evaluate("go(4,true)")
            if index == 0:
                p.screenshot(path="tests/world.jpg", quality=94)
            p.evaluate(
                'id=>document.querySelector(".a10-landmarks [data-far=\\""+id+"\\"]").click()',
                index,
            )
            p.evaluate("go(12,true)")
            shot("land" + str(index))
    elif effects:
        p.evaluate("go(8,true)")
        p.keyboard.press("f")
        p.evaluate("go(42,true)")
        assert shot("meteor")["combat"]["buildings"] == 1
        p.evaluate("go(100,true)")
        p.keyboard.press("4")
        p.keyboard.press("f")
        p.evaluate("go(51,true)")
        assert shot("rewind")["combat"]["rewind"] > 0
        p.evaluate("go(52,true)")
        p.keyboard.press("v")
        p.keyboard.down("w")
        p.evaluate("go(23,true)")
        s = shot("wings")
        assert s["realm"]["flying"] and s["combat"]["buildings"] == 0
    else:
        shot("play")
    b.close()
