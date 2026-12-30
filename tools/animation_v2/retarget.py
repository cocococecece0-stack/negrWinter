"""Extract only pose tracks using the project's pinned Quaternius retarget."""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import retarget_quaternius as source

TAKES = {
    "ual1": {
        "Idle_Loop": "breathe", "Walk_Loop": "walk", "Jog_Fwd_Loop": "run",
        "Sprint_Loop": "sprint", "Crouch_Fwd_Loop": "quiet", "Crouch_Idle_Loop": "low",
        "Jump_Start": "spring", "Jump_Loop": "float", "Jump_Land": "land",
        "Driving_Loop": "steer", "Roll": "roll", "Hit_Chest": "flinch",
        "Idle_Talking_Loop": "explain", "Interact": "reach", "Sitting_Enter": "enter",
        "Sitting_Exit": "exit", "Sitting_Idle_Loop": "sit", "Sitting_Talking_Loop": "chat",
        "Spell_Simple_Shoot": "cast", "Walk_Formal_Loop": "formal", "PickUp_Table": "take"
    },
    "ual2": {
        "Idle_FoldArms_Loop": "cold", "Idle_No_Loop": "scan", "Yes": "nod",
        "Hit_Knockback": "retreat", "Idle_Rail_Call": "call", "Shield_Dash": "dash",
        "NinjaJump_Land": "heavy", "ClimbUp_1m": "climb"
    },
}


def main(folder):
    clips = {}
    for pack, names in TAKES.items():
        gltf, raw, digest = source.read_glb(folder / (pack + ".glb"))
        if digest != source.PACKS[pack][0]:
            raise ValueError(f"{pack} expected {source.PACKS[pack][0]}, got {digest}")
        rig = source.Glb(gltf, raw)
        for take, name in names.items():
            seconds, times, pose = source.retarget(rig, take, name)
            clips[name] = dict(source=take, pack=pack, sha=digest, seconds=float(seconds),
                               loop=take.endswith("_Loop"), samples=[
                                   [v.tolist() for v in row] for row in zip(*pose.values())])
            print(take, name, round(seconds, 3), len(times))
    (folder / "takes.json").write_text(json.dumps(clips))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
