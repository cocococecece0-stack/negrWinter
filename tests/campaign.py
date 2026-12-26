"""Run a complete New Game path with unmodified movement and combat physics.
Drive the story via the camera, action buttons and regular player controls.
Reload the checkpoint before the final choice for each alternate ending.
"""

from playwright.sync_api import sync_playwright
from logic import open_game

with sync_playwright() as w:
    b, p, act, tick = open_game(w)
    tick()
    act("rift")
    assert tick(10)["saga"]["stage"] == 0
    p.keyboard.press("f")
    assert tick(55, 33)["saga"]["stage"] == 1
    p.keyboard.press("4")
    p.keyboard.press("f")
    s = tick(160, 33)
    assert s["saga"]["stage"] == 2, s["saga"]

    def travel(index):
        act("map")
        tick(5)
        if index == 0:
            p.screenshot(path="tests/atlas.jpg", quality=90)
        p.evaluate(
            """id=>document.querySelector('.a10-landmarks button[data-far="'+id+'"]').click()""",
            index,
        )
        s = tick(5)
        print("REGION", index, s["position"], flush=True)
        assert max(abs(s["position"][key]) for key in ["x", "z"]) > 600
        return s

    def fly(stage):
        if not tick()["realm"]["flying"]:
            p.keyboard.press("v")
        tick(4)
        p.keyboard.down("w")
        # Calibrate camera deltas using the standard mouse-look function.
        path = p.evaluate(
            """stage=>{
          let lastStep=-1,s=__negrWinter.getState(),pitch=.06,track=[];
          for(let seq=0;seq<260;seq++){
            if(s.saga.stage!==stage)break;
            const {x,y,z}=s.saga.goal,dx=x-s.position.x,dy=y-s.position.y,dz=z-s.position.z;
            const yaw=Math.atan2(-dx,-dz),tilt=Math.max(-1.32,Math.min(1.32,Math.atan2(dy,Math.hypot(dx,dz))));
            test.ye(s.yaw-yaw,pitch-tilt,1);pitch=tilt;
            s=go(4,25);
            if(s.saga.step!==lastStep||seq%50===0){lastStep=s.saga.step;track.push([seq,s.saga.stage,s.saga.step,s.position])}
            if(stage===5&&s.saga.hold>.21)break;
          }
          return track;
        }""",
            stage,
        )
        p.keyboard.up("w")
        print("COURSE", stage, path, flush=True)
        s = tick(15)
        if stage == 5:
            s = tick(405, 33)
        print("PROGRESS", s["saga"], flush=True)
        assert s["saga"]["stage"] == stage + 1, s["saga"]

    travel(0)
    fly(2)
    travel(1)

    def resume():
        p.reload()
        tick()
        act("rift")
        return tick(8)

    s = resume()
    assert (
        s["saga"]["stage"] == 3 and s["saga"]["best"] > 0 and s["position"]["x"] == 812
    ), s

    p.keyboard.press("5")
    p.keyboard.down("f")
    s = tick(340, 33)
    p.keyboard.up("f")
    print("FORGE", s["saga"], s["combat"], flush=True)
    assert s["saga"]["stage"] == 4
    travel(2)
    fly(4)
    travel(3)
    fly(5)
    act("map")
    tick(3)
    p.evaluate("""document.querySelector('[data-zone="0"]').click()""")
    s = tick(15)
    assert s["realm"]["region"] == 0
    checkpoint = p.evaluate('localStorage.getItem("nw10.letters")')
    p.keyboard.press("5")
    p.keyboard.press("f")
    s = tick(48, 33)
    assert s["saga"]["stage"] == 6, "ending should require six seals"
    p.keyboard.press("3")
    p.keyboard.press("f")
    s = tick(55, 33)
    print("ENDING", s["saga"], flush=True)
    assert s["saga"]["ending"] == "dawn"
    assert s["combat"]["buildings"] == 1
    assert resume()["saga"]["ending"] == "dawn"
    for key, expected in (("4", "loop"), ("5", "tide")):
        p.evaluate("v=>localStorage.setItem('nw10.letters',v)", checkpoint)
        s = resume()
        assert s["saga"]["stage"] == 6
        if key == "5":
            for gate in range(5):
                tick(70, 33)
                p.keyboard.down("s")
                s = tick(63, 33)
                p.keyboard.up("s")
                assert s["realm"]["region"] == gate + 1, s
            assert resume()["realm"]["found"] == 6
        p.keyboard.press(key)
        p.keyboard.press("f")
        s = tick(50, 33)
        print("ENDING", s["saga"], flush=True)
        assert s["saga"]["ending"] == expected and s["combat"]["weatherLock"]
    p.keyboard.press("j")
    assert tick(3)["mode"] == "pause"
    assert p.evaluate('!document.getElementById("journal10").hidden')
    act("restart10")
    assert tick(3)["saga"]["stage"] == 0
    b.close()
    print("CAMPAIGN OK")
