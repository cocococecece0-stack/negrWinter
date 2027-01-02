"""Loopback HTTPS with the production downloader. No credentials or exported app."""
import argparse
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import hashlib
import json
import os
from pathlib import Path
import re
import ssl
import subprocess
import tempfile
import threading
import time

from district_view import stripped

ROOT = Path(__file__).resolve().parents[2]


class Receiver(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path not in self.server.paths:
            self.send_error(404)
            return
        self.server.gets.append(self.path)
        src = self.server.paths[self.path]
        blob = src.read_bytes()
        tag = f'"{src.stem}"'
        offset = 0
        if 'Range' in self.headers:
            match = re.fullmatch(r'bytes=(\d+)-', self.headers['Range'])
            if not match or self.headers.get('If-Range') != tag:
                self.send_error(400)
                return
            offset = int(match[1])
            self.server.resumes.append(offset)
        self.send_response(206 if offset else 200)
        if offset:
            self.send_header('Content-Range', f'bytes {offset}-{len(blob)-1}/{len(blob)}')
        self.send_header('Content-Length', str(len(blob)-offset))
        self.send_header('ETag', tag)
        self.end_headers()
        if self.server.corrupt and len(blob) > 100000:
            blob = blob[:-1]+bytes([blob[-1] ^ 1])
        try:
            # Break a real TLS body after its full Content-Length was advertised.
            if self.server.drop and len(blob)>524288:
                self.wfile.write(blob[offset:offset+524288])
                self.close_connection=True
                return
            self.wfile.write(blob[offset:])
        except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
            pass  # paused client


@contextmanager
def server(temp, env, paths):
    cert, key = temp/'loop.crt', temp/'loop.key'
    subprocess.run(['openssl','req','-nodes','-newkey','rsa:2048','-x509','-days','1',
                    '-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost',
                    '-keyout',key,'-out',cert], check=True, stderr=subprocess.PIPE)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(cert, key)
    with ThreadingHTTPServer(('127.0.0.1',0), Receiver) as http:
        http.socket = ctx.wrap_socket(http.socket, server_side=True)
        http.paths = paths
        http.gets = []
        http.drop = False
        http.resumes = []
        http.corrupt = False
        env.update(NW_TEST_PORT=str(http.server_port), NW_TEST_CERT=str(cert))
        worker = threading.Thread(target=http.serve_forever, daemon=True)
        worker.start()
        try:
            yield http
        finally:
            http.shutdown()
            worker.join()
            env.pop('NW_TEST_PORT')
            env.pop('NW_TEST_CERT')


def run(a, temp):
    data = temp/'w4-fixture-district'
    env = dict(os.environ, NW_PACK_OUT=str(temp), XDG_DATA_HOME=str(data),
               XDG_CONFIG_HOME=str(temp/'config'), XDG_CACHE_HOME=str(temp/'cache'))
    profile = 'bptc' if a.pc else 'astc'
    directory = temp/profile
    a.logs.mkdir(parents=True, exist_ok=True)

    if a.cities:
        from district_lane import reviewed_cities
        reviewed_cities()
        a.corridors = True
    project = ROOT

    def launch(label, *options, script='session', hz=30):
        log = a.logs/f'{profile}-{label}.log'
        cmd = [os.getenv('GODOT','godot'),'--headless','--fixed-fps',str(hz),
               '--rendering-method','forward_plus' if a.pc else 'mobile','--resolution','2436x1125','--script',f'tools/packs/district_{script}.gd',
               '--','--disposable','--title-menu','--touch','--pc' if a.pc else '--ios',*options]
        if project != ROOT:
            cmd.append('--split')
        if a.corridors:
            cmd.append("--corridors")
        if a.cities:
            cmd.append("--cities")
        if hz == 30:
            cmd.append('--30hz')
        then = time.monotonic()
        with log.open('w') as output:
            if "--kill-point" in options:
                marker = directory/"body.ready"
                if marker.exists() or data.parent != temp:
                    raise SystemExit("not an isolated writer")
                with subprocess.Popen(cmd,cwd=project,env=env,stdout=output,stderr=subprocess.STDOUT) as writer:
                    try:
                        while not marker.exists() and writer.poll() is None and time.monotonic()-then<60:
                            time.sleep(.025)
                    finally:
                        if writer.poll() is None:
                            writer.kill()
                        writer.wait(timeout=10)
                partial, = data.rglob("*.pck.part")
                if (not marker.exists() or not 0<partial.stat().st_size<=int(marker.read_text())
                        or list(data.rglob("wave4_media/v1/current")) or "ERROR:" in log.read_text()):
                    raise SystemExit("writer was not interrupted in the body")
                print("KILLED_WRITER", writer.returncode, partial.stat().st_size, flush=True)
                return partial.stat().st_size
            proc = subprocess.run(cmd,cwd=project,env=env,timeout=180,stdout=output,stderr=subprocess.STDOUT)
        text = log.read_text(errors='replace')
        print(profile, label, proc.returncode, round(time.monotonic()-then,3), flush=True)
        if proc.returncode or 'ERROR:' in text or 'FAIL ' in text or (script=='session' and 'DISTRICT_END []' not in text):
            raise SystemExit(f'Inspect {log}')

    launch('cold','--fixture',script='bake')
    launch('warm','--fixture',script='bake')
    launch('integrity',script='integrity')
    project = stripped(ROOT,directory,temp/'lean',a.corridors,a.cities)
    launch('missing','--missing')
    if a.cities:
        launch('upgrade','--upgrade')
    paths = {}
    generations=[]
    for index in (1,2):
        catalog = json.loads((directory/f'fixture{index}.json').read_text())
        packs=json.loads(catalog['payload'])['packs']
        generations.append({row["id"]:"/"+row["path"] for row in packs})
        for row in packs:
            paths['/'+row['path']] = directory/row['path']
    changed={key for key,path in generations[1].items() if generations[0].get(key)!=path}
    if a.corridors and changed!={"corridors"}:
        raise SystemExit(f"Expected a one-pack update, got {changed}")
    if not changed:
        raise SystemExit("Fixture must exercise two different generations")
    with server(temp,env,paths) as http:
        http.corrupt = True
        launch('bad','--install','--corrupt')
        http.corrupt = False
        if a.cities:
            prefix = launch('kill','--install','--kill-point')
        launch('cut','--install','--cut')
        if a.cities and http.resumes!=[prefix]:
            raise SystemExit(f"no exact Range after termination {http.resumes}")
        launch('resumed','--launcher')
        if len(http.resumes)<2 or min(http.resumes)<=0:
            raise SystemExit(f'Ranges missing {http.resumes}')
        print('HTTPS 206', http.resumes)
    # No previous generation yet. Truncate only the unmounted core file.
    media = next(data.rglob('wave4_media/v1'))
    original = (media/'current').read_bytes()
    current = json.loads(original)['manifest']
    core = media/(json.loads(current['payload'])['packs'][0]['sha256']+'.pck')
    core.write_bytes(core.read_bytes()[:32])
    with server(temp,env,paths):
        launch('only-copy','--install','--only-copy')
    if (media/'current').read_bytes()!=original or (media/'previous').exists():
        raise SystemExit("repair changed the sole manifest")
    if a.delivery_only:
        print('DISTRICT_DELIVERY_PASS',profile)
        return
    launch('offline','--regions')
    launch('continue','--continue',hz=60)
    if a.corridors:
        def saves():
            return {p:hashlib.sha256(p.read_bytes()).hexdigest()
                    for p in data.rglob("worlds/*/*.json*") if p.is_file()}

        before=saves()
        with server(temp,env,paths) as http:
            http.drop=True
            launch('lost','--install','--update','--lost')
        if not before or before!=saves() or (media/'current').read_bytes()!=original:
            raise SystemExit("incomplete update touched saves or switched content")
        print("UNCHANGED_SAVE_FILES",len(before))
        launch('still-offline','--continue')
    with server(temp,env,paths) as http:
        launch('update','--install','--update')
        if a.corridors and (len(http.resumes)!=1 or not 0<http.resumes[0]<=524288):
            raise SystemExit(f"missing retry Range {http.resumes}")
        if sorted(http.gets)!=sorted(generations[1][key] for key in changed):
            raise SystemExit(f"Unexpected update downloads: {http.gets}")
        print("HTTPS_UPDATE",sorted(changed),sum(paths[k].stat().st_size for k in http.gets))
    launch('latest','--continue','--latest',hz=60)
    media = next(data.rglob('wave4_media/v1'))
    latest = json.loads((media/'current').read_text())['manifest']
    # Damage the updated member, never a blob shared with the previous generation.
    newest = next(row for row in json.loads(latest['payload'])['packs'] if row['id'] in changed)
    path = media/(newest['sha256']+'.pck')
    damaged = path.read_bytes()
    path.write_bytes(damaged[:-1]+bytes([damaged[-1]^1]))
    launch('rollback','--continue')
    with server(temp,env,paths):
        launch('repair','--install','--update')
    launch('restored','--continue','--latest',hz=60)
    print('DISTRICT_PASS',profile)


if __name__=='__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--logs',type=Path,required=True)
    parser.add_argument('--corridors',action='store_true')
    parser.add_argument('--cities',action='store_true')
    parser.add_argument('--delivery-only',action='store_true',help='stop before region gates')
    parser.add_argument('--pc',action='store_true')
    with tempfile.TemporaryDirectory(prefix='district-') as folder:
        run(parser.parse_args(),Path(folder))
