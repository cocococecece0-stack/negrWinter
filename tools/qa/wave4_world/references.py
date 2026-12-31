"""Run from the unmodified #119 checkout after Godot import and audit.py."""
import json, os, subprocess, sys
from pathlib import Path

audit = json.loads(Path("build/qa/resources.json").read_text())
tracked = set(subprocess.check_output(["git","ls-files"],text=True).splitlines())
assert audit["sha"] == "ce7b76b7bcc59a249ee4d98aaffaadb18aa1476a"
rows = []
textures = dict(zip(["mobile","mobile_far","pc"],["arm","diff","nor_gl"]))
for issue in audit["issues"]:
    if issue.startswith("unreviewed audio "):
        target = issue.split()[-1]
        assert target in tracked and target+".import" in tracked
        rows.append([issue,"review required","res://"+target])
        continue
    caller, ref = issue.split(" -> ")
    if ref.startswith("res://assets/north/snow_02_"):
        text = Path(caller).read_text()
        assert '"res://assets/north/snow_02_"+suf+".jpg"' in text
        target = 'assets/north/snow_02_'+textures[ref.removeprefix("res://assets/north/snow_02_")[:-4]]+'.jpg'
        kind = "invented GLB suffix (test JPG set once)"
        assert target+".import" in tracked
    else:
        assert ref.startswith("../")
        target = os.path.normpath(Path(caller).parent/ref)
        kind = "relative path"
    assert target in tracked and Path(target).is_file(), target
    rows.append([issue,kind,"res://"+target])
Path(sys.argv[1]).write_text(json.dumps(rows,indent=2)+"\n")
print(len(rows),"tracked references",len(set(row[-1] for row in rows)),"unique")
