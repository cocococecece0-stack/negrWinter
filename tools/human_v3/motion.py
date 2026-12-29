"""Retarget additional non-combat actions from the two pinned CC0 originals."""
from pathlib import Path
import hashlib
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import retarget_quaternius as ual

dst = Path(__file__).resolve().parents[2] / "assets/human_v3"
sources = [
    ("characters-1/UAL1_Standard.glb", {
        "Walk_Formal_Loop": "formal", "Idle_Talking_Loop": "talk",
        "Interact": "reach", "PickUp_Table": "lift",
        "Sitting_Enter": "sit", "Sitting_Exit": "rise",
        "Sitting_Idle_Loop": "rest", "Sitting_Talking_Loop": "chat",
    }),
    ("packs-2/Universal-Animation-Library-2-Standard.zip", {
        "Idle_FoldArms_Loop": "wait", "Yes": "nod",
    }),
]
clips = []
record = []
for i, (url, actions) in enumerate(sources, 1):
    source = Path(sys.argv[1]) / f"UAL{i}_Standard.glb"
    j, b, digest = ual.read_glb(source)
    assert digest == ual.PACKS[f"ual{i}"][0]
    record.append(dict(author="Quaternius with Gonzalo Furnier", license="CC0-1.0",
                       release="https://github.com/WaviestSun/atelier-packs/releases/download/" + url,
                       file=source.name, sha256=digest, clips=actions))
    if i == 2:
        record[-1]["zip_sha256"] = "4008ea208a604773a2b2177d965f0f5d3195498b5bf838c3f5785d68e95f2a68"
    rig = ual.Glb(j, b)
    for take, name in actions.items():
        duration, times, poses = ual.retarget(rig, take, name)
        clips.append((name, take, duration, times, poses))
        print(name, round(duration, 2), len(times))
out = dst / "actions.tres"
ual.serialize(clips, out)
text = out.read_text()
for name, take, *_ in clips:
    if take.endswith("_Loop"):
        pos = text.index("loop_mode = 0", text.index(f'id="{name}"'))
        text = text[:pos] + text[pos:].replace("loop_mode = 0", "loop_mode = 1", 1)
out.write_text(text)
(dst / "motion.json").write_text(json.dumps(record, indent=2) + "\n")
