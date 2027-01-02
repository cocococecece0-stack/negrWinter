"""Loopback HTTPS with the production downloader. No credentials or exported app."""
import argparse
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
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

    project = ROOT

    def launch(label, *options, script='session', hz=30):
        log = a.logs/f'{profile}-{label}.log'
        cmd = [os.getenv('GODOT','godot'),'--headless','--fixed-fps',str(hz),
               '--rendering-method','forward_plus' if a.pc else 'mobile','--resolution','2436x1125','--script',f'tools/packs/district_{script}.gd',
               '--','--disposable','--title-menu','--touch','--pc' if a.pc else '--ios',*options]
        if project != ROOT:
            cmd.append('--split')
        if hz == 30:
            cmd.append('--30hz')
        then = time.monotonic()
        with log.open('w') as output:
            proc = subprocess.run(cmd,cwd=project,env=env,timeout=180,stdout=output,stderr=subprocess.STDOUT)
        text = log.read_text(errors='replace')
        print(profile, label, proc.returncode, round(time.monotonic()-then,3), flush=True)
        if proc.returncode or 'ERROR:' in text or 'FAIL ' in text or (script=='session' and 'DISTRICT_END []' not in text):
            raise SystemExit(f'Inspect {log}')

    launch('cold','--fixture',script='bake')
    launch('warm','--fixture',script='bake')
    launch('integrity',script='integrity')
    project = stripped(ROOT,directory,temp/'lean')
    launch('missing','--missing')
    paths = {}
    for index in (1,2):
        catalog = json.loads((directory/f'fixture{index}.json').read_text())
        for row in json.loads(catalog['payload'])['packs']:
            paths['/'+row['path']] = directory/row['path']
    with server(temp,env,paths) as http:
        http.corrupt = True
        launch('bad','--install','--corrupt')
        http.corrupt = False
        launch('cut','--install','--cut')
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
    launch('offline','--regions')
    launch('continue','--continue',hz=60)
    with server(temp,env,paths):
        launch('update','--install','--update')
    launch('latest','--continue','--latest',hz=60)
    media = next(data.rglob('wave4_media/v1'))
    latest = json.loads((media/'current').read_text())['manifest']
    path = media/(json.loads(latest['payload'])['packs'][1]['sha256']+'.pck')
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
    parser.add_argument('--pc',action='store_true')
    with tempfile.TemporaryDirectory(prefix='district-') as folder:
        run(parser.parse_args(),Path(folder))
