#!/usr/bin/env python3
"""Annonces enregistrées du Loto : une par boule, voix française de synthèse Piper (hors ligne),
style animateur de salle.

    pip install piper-tts num2words
    (voix « siwis » : https://huggingface.co/rhasspy/piper-voices/tree/main/fr/fr_FR/siwis/medium,
     fichiers fr_FR-siwis-medium.onnx et .onnx.json dans le dossier donné par --voix)
    python3 tools/voix_loto.py --voix /chemin/des/voix     → app/assets/voix/loto_1.ogg … loto_90.ogg

« Le vingt-deux ! … Deux et deux ! … Les deux canards ! » : les surnoms sont lus dans
NICKNAMES de server/src/games/loto.js (relancer le script si on les change).
"""
import argparse
import re
import subprocess
import tempfile
import wave
from pathlib import Path

from num2words import num2words
from piper_tts import PiperVoice, SynthesisConfig

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'app' / 'assets' / 'voix'


def nicknames():
    src = (ROOT / 'server' / 'src' / 'games' / 'loto.js').read_text(encoding='utf-8')
    block = re.search(r'export const NICKNAMES = \{(.*?)\};', src, re.S).group(1)
    return {int(n): t for n, t in re.findall(r"(\d+): '([^']*)'", block)}


def mots(n):
    return num2words(n, lang='fr')


def phrases(n, nick):
    """Les morceaux de l'annonce, chacun avec son réglage de voix"""
    out = [(f'Le {mots(n)} !', 1.18)]  # le numéro, bien détaché
    if n >= 10 and n % 10:
        out.append((f'{mots(n // 10).capitalize()}, et {mots(n % 10)} !', 1.08))
    if nick:
        out.append((nick[0].upper() + nick[1:] + ' !', 1.05))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--voix', default='.', help='dossier contenant fr_FR-siwis-medium.onnx')
    ap.add_argument('--seul', type=int, help='ne fabriquer que cette boule')
    a = ap.parse_args()
    voice = PiperVoice.load(str(Path(a.voix) / 'fr_FR-siwis-medium.onnx'))
    nick = nicknames()
    OUT.mkdir(parents=True, exist_ok=True)
    nums = [a.seul] if a.seul else range(1, 91)
    with tempfile.TemporaryDirectory() as tmp:
        for n in nums:
            parts = []
            for i, (text, speed) in enumerate(phrases(n, nick.get(n))):
                p = Path(tmp) / f'{n}_{i}.wav'
                with wave.open(str(p), 'wb') as w:
                    # noise_scale plus haut = voix plus vivante, « animateur »
                    voice.synthesize_wav(text, w, syn_config=SynthesisConfig(length_scale=speed, noise_scale=.8, noise_w_scale=.9))
                parts.append(p)
            # Assemblage avec des pauses, voix un peu plus aiguë et entraînante,
            # léger écho de salle, volume égalisé
            inputs, chain = [], []
            for i, p in enumerate(parts):
                inputs += ['-i', str(p)]
                pause = .38 if i == 0 else .3
                chain.append(f'[{i}:a]aresample=44100,apad=pad_dur={pause if i < len(parts) - 1 else .15}[p{i}]')
            cat = ''.join(f'[p{i}]' for i in range(len(parts)))
            graph = ';'.join(chain) + f';{cat}concat=n={len(parts)}:v=0:a=1,' \
                'asetrate=44100*1.04,aresample=44100,atempo=1/1.04,' \
                'aecho=0.8:0.6:45|80:0.18|0.10,acompressor=threshold=-18dB:ratio=3:attack=5:release=80,' \
                'loudnorm=I=-15:TP=-1.5,aformat=channel_layouts=mono'
            dst = OUT / f'loto_{n}.ogg'
            subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', *inputs, '-filter_complex', graph,
                            '-c:a', 'libopus', '-b:a', '32k', str(dst)], check=True)
            print(dst.name)


if __name__ == '__main__':
    main()
