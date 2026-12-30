#!/usr/bin/env python3
"""Serial Godot gates. No capture, no real player profiles, no successful empty runs."""
from pathlib import Path
import argparse
import json
import os
import platform
import re
import signal
import subprocess as sp
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
ERROR = re.compile(r'SCRIPT ERROR|PARSE ERROR|SHADER ERROR|SHADER COMPILATION FAILED|COMPILE ERROR|^(?:\s|\x1b\[[0-9;]*m)*ERROR:|ObjectDB instances (?:were )?leaked|resources still in use|Program crashed|Assertion failed', re.I | re.M)
MARKERS = {'mesh_inventory': 'MESH_INVENTORY ', 'test_city_art': 'CITY ART:',
           'cases': 'CASES_PASS 4 stories', 'layout': 'LAYOUT_DONE ',
           'test_aurelia': 'PASS: Aurelia street', 'retention': 'PASS: retired tiles released=400'}
QUICK = ('versions', 'slots', 'history', 'transition', 'lifecycle', 'recovery', 'test_world_state', 'test_expedition_gestures', 'test_transit_input', 'test_morozov_atlas')


def engine_version(editor):
    version = sp.check_output([editor, '--version'], text=True, timeout=20).strip()
    if version != '4.7.2.stable.official.ed1daf0bf':
        raise SystemExit('Expected official Godot 4.7.2, got '+version)
    return version


def isolated(home):
    return dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home,
                XDG_CACHE_HOME=home, XDG_STATE_HOME=home, CFFIXED_USER_HOME=home,
                APPDATA=home, LOCALAPPDATA=home)


def jobs(group):
    if group == 'import':
        yield 'import', ['--headless', '--import'], '[ DONE ] loading_editor_layout', 7200
        return
    if group in ('quick', 'full'):
        yield 'lifecycle-30', ['--headless','--fixed-fps','30','--resolution','2436x1125','--script',
              'tools/release/lifecycle.gd','--','--touch','--release-qa','--hz30'], 'PASS six fingers', 180
        for mode in ('touch', 'pc'):
            yield 'main-' + mode, ['--headless', '--max-fps', '60', '--quit-after', '480',
                                    '--', '--' + mode, '--smoke'], 'WINTER PASS', 120
    if group == 'soak':
        yield 'soak', ['--headless','--fixed-fps','30','--script','tools/release/soak.gd',
                       '--','--touch','--release-qa'], 'PASS 1200s plus 400s repeat', 900
        return
    if group in ('full', 'routes'):
        for name,path,marker in [('aurelia-audit','aurelia_art/audit','PASS: all streamed tiles'),
                                 ('interiors','authentic/routes','INTERIOR_ROUTES rooms='),
                                 ('visits','authentic/visits','GUEST_VISITS guests=7')]:
            yield name,['--headless','--fixed-fps','60','--script','tools/'+path+'.gd','--','--touch'],marker,360
    specs = sorted(Path('native/tests').glob('*.gd')) if group in ('quick', 'full') else []
    if group in ('quick','full'):
        specs.append(Path('tools/release/recovery.gd'))
        specs.extend(Path('tools/release')/(name+'.gd')
                     for name in ('lifecycle','slots','history','transition','versions'))
    if group == 'quick':
        specs = [p for p in specs if p.stem in QUICK]
    if group in ('routes', 'full'):
        specs += [Path('tools/playability/' + f + '.gd') for f in ('layout', 'paths', 'cases')]
        specs += [Path('tools/transport/' + f + '.gd') for f in ('journey', 'passage', 'handling', 'shuttle', 'loading', 'shaft')]
        specs.extend(Path('tools/release') / (n+'.gd') for n in ('retention','roundtrip','revisit'))
        for rate in ('30','60'):
            yield 'edges-'+rate, ['--headless','--fixed-fps',rate,'--script','tools/release/soak.gd',
                  '--','--touch','--release-qa','--edges','--hz'+rate], 'PASS district holds '+rate, 180
        for zone in ('0','8','9'):
            yield 'boundary-'+zone, ['--headless','--fixed-fps','60','--script',
                  'tools/release/boundary.gd','--','--touch','--release-qa',zone], 'PASS boundary '+zone, 180
    for path in specs:
        name = path.stem
        args = ['--headless', '--fixed-fps', '60', '--script', str(path), '--', '--touch']
        if path.parent == Path('tools/release'): args.append('--release-qa')
        if name == 'lifecycle': args[1:1] = ['--resolution','2436x1125']
        if name in ('paths', 'cases'):
            args.append('--case-test')
        if name == 'test_morozov_atlas':
            args[1] = '--max-fps'
            args.append('--atlas-test')
        yield name, args, MARKERS.get(name, 'PASS'), 180


ANSI = re.compile(r'\x1b\[[0-9;]*m')


def scrub(text):
    text = ANSI.sub('', text).replace(str(ROOT), '<project>')
    text = re.sub(r'/(?:private/)?(?:home|Users|workspace|var/folders|tmp|opt/hostedtoolcache)/[^\s"\']+', '<local>', text)
    return re.sub(r'(?i)(?:gh[pousr]_|github_pat_|bearer +)[a-z0-9._-]+', '<redacted>', text)


def run(cmd, log, env, timeout, marker):
    start = time.monotonic()
    cpu = os.times()
    peak_kib = 0
    with log.open('wb') as out:
        proc = sp.Popen(cmd, env=env, stdout=out, stderr=sp.STDOUT, start_new_session=True)
        deadline = start + timeout
        heartbeat = start
        reason = ''
        checked = 0
        while proc.poll() is None:
            now = time.monotonic()
            try:
                status = Path(f'/proc/{proc.pid}/status').read_text()
                peak = re.search(r'^VmHWM:\s+(\d+)', status, re.M)
                if peak:
                    peak_kib = max(peak_kib, int(peak[1]))
            except OSError:
                pass
            if log.stat().st_size > 16 * 1024**2:
                reason = 'oversize_log'
            elif now >= deadline:
                reason = 'timeout'
            elif log.stat().st_size > checked:
                with log.open('rb') as stream:
                    stream.seek(max(0,checked-256))
                    if ERROR.search(stream.read().decode(errors='replace')):
                        reason = 'engine_error'
                    checked = stream.tell()
            if reason:
                try:
                    os.killpg(proc.pid, signal.SIGTERM)
                    proc.wait(timeout=4)
                except sp.TimeoutExpired:
                    os.killpg(proc.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                break
            if now - heartbeat > 30:
                print(f'{log.name} +{now-start:.0f}s {log.stat().st_size} bytes', flush=True)
                heartbeat = now
            time.sleep(.25)
        code = proc.wait()
    with log.open('rb') as src:
        text = scrub(src.read(16*1024**2).decode(errors='replace'))
    match = ERROR.search(text)
    reason = reason or ('engine_error' if match else 'exit' if code else
                        'oversize_log' if log.stat().st_size > 16 * 1024**2 else
                        'missing_marker' if marker not in text else 'pass')
    log.write_text(text)
    end = os.times()
    return dict(name=log.stem, command=[scrub(arg) for arg in cmd], sampled_peak_kib=None if cmd[0]=="xvfb-run" else peak_kib or None,
                cpu_s=round(end.children_user+end.children_system-cpu.children_user-cpu.children_system,3), status=reason, exit=code, log=log.name,
                seconds=round(time.monotonic()-start, 3), marker=marker,
                diagnostic=text[match.start():match.start()+380] if match else '')


def main():
    os.chdir(ROOT)
    (ROOT/"build").mkdir(exist_ok=True)
    (ROOT/"build"/".gdignore").touch()
    parser = argparse.ArgumentParser()
    parser.add_argument('group', choices=['import', 'quick', 'routes', 'full', 'soak'])
    parser.add_argument('--fixture', type=Path, help='Check a copy of a sector JSON with quick --only ^slots$')
    parser.add_argument('--only', help='regular expression for names')
    parser.add_argument('--out', type=Path, default=Path('build/qa'))
    parser.add_argument('--godot', default=os.getenv('GODOT', 'godot'))
    a = parser.parse_args()
    version = engine_version(a.godot)
    tests = [j for j in jobs(a.group) if not a.only or re.search(a.only, j[0])]
    if not tests:
        raise SystemExit('No tests selected')
    if a.fixture and (len(tests)!=1 or tests[0][0]!='slots' or not a.fixture.is_file()):
        parser.error('expected a sector file and --only ^slots$')
    folder = a.out.resolve() / a.group
    folder.mkdir(exist_ok=True, parents=True)
    report = dict(platform=platform.platform(), engine=version, sha=sp.check_output(['git','rev-parse','HEAD'], text=True).strip(),
                  selected=[j[0] for j in tests], results=[])
    for name, args, marker, limit in tests:
        with tempfile.TemporaryDirectory(prefix='winter-') as home:
            env = isolated(home)
            if a.fixture:
                copy = Path(home)/'input.json'
                copy.write_bytes(a.fixture.read_bytes())
                args += ['--fixture',str(copy)]
            result = run([a.godot, *args], folder/(name+'.log'), env, limit, marker)
        report['results'].append(result)
        print(name, result['status'], result['exit'], result['seconds'], result['diagnostic'], flush=True)
        (folder/'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    return int(any(t['status'] != 'pass' for t in report['results']))


if __name__ == '__main__':
    sys.exit(main())
