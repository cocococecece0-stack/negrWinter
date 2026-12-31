"""Make a throwaway, already-imported editor tree. No project or export writes upstream."""
import argparse, shutil, subprocess
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
DOC=ROOT/'docs/handoff/wave4/boot-audio'

def stage(src:Path,dst:Path):
    assert (src/'.godot/imported').is_dir()
    dst.mkdir(exist_ok=False)
    for name in ['project.godot','export_presets.cfg']:
        shutil.copy2(src/name,dst)
    for name in ['native','platform','tools']:
        shutil.copytree(src/name,dst/name)
    for name in ['native/core','native/cinematics_v2','platform/ios_launch','tools/cinematics_v2','tools/perf/boot_and_stream_v4','tools/build_audit']:
        shutil.copytree(ROOT/name,dst/name,dirs_exist_ok=True,ignore=shutil.ignore_patterns('__pycache__'))
    (dst/'assets').mkdir()
    for name in (src/'assets').iterdir():
        if name.name!='cinematics_v2':
            (dst/'assets'/name.name).symlink_to(name.resolve(),target_is_directory=name.is_dir())
    shutil.copytree(ROOT/'assets/cinematics_v2',dst/'assets/cinematics_v2')
    (dst/'.godot').mkdir()
    (dst/'.godot/imported').symlink_to((src/'.godot/imported').resolve(),target_is_directory=True)
    for name in ('global_script_class_cache.cfg','uid_cache.bin'):
        if (src/'.godot'/name).exists(): shutil.copy2(src/'.godot'/name,dst/'.godot')
    for patch in sorted(DOC.glob('*.patch')):
        for option in (['--check'],[]):
            subprocess.run(['git','apply',*option,str(patch)],cwd=dst,check=True)
    print('Staged source only',dst)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('source',type=Path)
    parser.add_argument('new_directory',type=Path)
    args=parser.parse_args()
    stage(args.source,args.new_directory)
