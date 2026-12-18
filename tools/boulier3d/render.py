#!/usr/bin/env python3
"""Vidéos 3D du boulier du Loto (écran TV), rendues image par image dans Chrome sans écran.

    pip install playwright pillow numpy && playwright install chromium   (ou --chrome /usr/bin/google-chrome)
    python3 tools/boulier3d/render.py

Sorties dans app/assets/loto/ :
  boulier.mp4   720 × 752, H.264 Baseline, une seule vidéo (un seul décodeur sur beaucoup de TV) :
                0 → 8 s : boucle de repos (la fin se fond dans le début : pas de saut) ;
                8 → 12 s : tirage, mélange 1,1 s, une boule disparaît, les autres retombent ;
                images clés à 0 et 8 s ; l'image de 8 s est exactement celle de 0 s
  boulier.json        positions à l'écran (fractions de la vidéo) pour que l'appli dessine la boule tirée :
                      départ dans la sphère, tube jusqu'au présentoir, rayon de la boule

three.js (0.160.0) est récupéré avec `npm pack`. La scène est dans scene.html (caméra fixe, hasard à graine).
"""
import argparse
import base64
import io
import json
import shutil
import subprocess
import tempfile
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / 'app' / 'assets' / 'loto'
FPS = 30
SETTLE_S = 3      # les boules retombent avant le début (pas filmé)
IDLE_S = 9        # filmé ; la boucle garde 1 s → 9 s, la dernière seconde fondue dans [0, 1]
MIX_S = 1.1       # mélange au début du tirage (comme LotoMachine)
DRAW_S = 4.0
H, CROP = 760, 8
VH = H - CROP  # hauteur de la vidéo


def fix(pt):
    """Position en fraction de l'image rendue → fraction de la vidéo recadrée"""
    return [pt[0], round((pt[1] * H - CROP) / VH, 4)]


def encode(frames_dir, dst):
    # 720 × 752 (multiples de 16 : certains décodeurs de TV refusent sinon), profil Baseline :
    # on enlève 8 px de fond vide en haut de l'image rendue en 720 × 760
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-framerate', str(FPS), '-i', str(frames_dir / '%04d.png'),
                    '-vf', f'crop=720:{VH}:0:{CROP}',
                    '-c:v', 'libx264', '-profile:v', 'baseline', '-level', '3.1', '-pix_fmt', 'yuv420p',
                    '-g', '15', '-force_key_frames', f'0,{IDLE_S - 1}',
                    '-preset', 'veryfast', '-crf', '21', '-movflags', '+faststart', '-an', str(dst)], check=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--chrome', help='Chrome à utiliser (sinon celui de Playwright)')
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        shutil.copy(Path(__file__).parent / 'scene.html', tmp / 'scene.html')
        subprocess.run(['npm', 'pack', 'three@0.160.0', '--silent'], cwd=tmp, check=True, capture_output=True)
        subprocess.run(['tar', 'xzf', 'three-0.160.0.tgz'], cwd=tmp, check=True)
        (tmp / 'package').rename(tmp / 'three')
        srv = ThreadingHTTPServer(('127.0.0.1', 0), partial(SimpleHTTPRequestHandler, directory=str(tmp)))
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        url = f'http://127.0.0.1:{srv.server_address[1]}/scene.html'

        with sync_playwright() as p:
            args = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']
            b = p.chromium.launch(executable_path=a.chrome, args=args) if a.chrome else p.chromium.launch(args=args)
            pg = b.new_page(viewport={'width': 720, 'height': 760})
            pg.goto(url)
            pg.wait_for_function('window.ready === true', timeout=60000)

            def shot():
                data = pg.evaluate('frame(true)')
                return Image.open(io.BytesIO(base64.b64decode(data.split(',', 1)[1]))).convert('RGB')

            def skip(seconds):
                pg.evaluate(f'(() => {{ for (let i = 0; i < {round(seconds * FPS)}; i++) frame(false); }})()')

            # Boucle de repos
            pg.evaluate('init()')
            skip(SETTLE_S)
            idle = []
            for i in range(IDLE_S * FPS):
                idle.append(shot())
                if i % 30 == 0:
                    print(f'repos {i}/{IDLE_S * FPS}', flush=True)
            # Une seule vidéo (beaucoup de TV n'ont qu'un décodeur matériel : deux vidéos à la fois
            # faisaient planter MediaCodec) : la boucle de repos de 0 à 8 s, puis le tirage de 8 à 12 s
            loop_dir = tmp / 'boulier'
            loop_dir.mkdir()
            n = (IDLE_S - 1) * FPS
            for i in range(n):
                t = 1 + i / FPS
                img = idle[FPS + i]
                if t >= IDLE_S - 1:  # dernière seconde : fondue vers le début de la boucle
                    w = t - (IDLE_S - 1)
                    img = Image.fromarray((np.asarray(img, np.float32) * (1 - w) + np.asarray(idle[FPS + i - n], np.float32) * w).round().astype(np.uint8))
                img.save(loop_dir / f'{i:04d}.png')

            # Tirage : part de l'image 0 de la boucle (= 1 s après la fin de SETTLE_S)
            pg.evaluate('init()')
            pg.evaluate(f'(() => {{ for (let i = 0; i < {(SETTLE_S + 1) * FPS}; i++) frame(false); }})()')
            draw_dir = loop_dir
            start = None
            for i in range(round(DRAW_S * FPS)):
                if i == 1:
                    pg.evaluate(f'mix({MIX_S})')
                if i == round(MIX_S * FPS) + 1:
                    start = pg.evaluate('grab()')['start']
                shot().save(draw_dir / f'{n + i:04d}.png')
                if i % 30 == 0:
                    print(f'tirage {i}/{round(DRAW_S * FPS)}', flush=True)
            encode(loop_dir, OUT / 'boulier.mp4')

            geo = pg.evaluate('geometry()')
            geo['start'] = start
            geo['h'] = VH
            geo['loopEnd'] = IDLE_S - 1
            geo['drawEnd'] = IDLE_S - 1 + DRAW_S
            geo['tube'] = [fix(p) for p in geo['tube']]
            for k in ('tray', 'start'):
                geo[k] = fix(geo[k])
            (OUT / 'boulier.json').write_text(json.dumps(geo, ensure_ascii=False))
            b.close()
        srv.shutdown()
    for f in ('boulier.mp4', 'boulier.json'):
        print(f, (OUT / f).stat().st_size // 1024, 'Ko')


if __name__ == '__main__':
    main()
