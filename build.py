#!/usr/bin/env python3
"""Build Stomp DXL: HX Stomp XL firmware 3.80.0 with the features in README.md, from your own copy of the stock firmware.

usage: python build.py HX_Stomp_XL_v3.80.0_0x103966115.hxf [-o OUT.hxf] [--keep] [--no-check]

The stock file is the one Line 6 Updater installs (MD5 329e3a26d60d3de1988b6785fa833ee1); it is never modified. The build
runs four steps, each reading the previous one's output:
  1. NAM A2 Lite              third_party/hx-stomp-nam-lite/build.py   (nocaseguy, GPL-3.0)
  2. the Metronome's click    third_party/hxtra/tools/patch_click.py   (wisemandenny, GPL-3.0)
  3. footswitches, screen, snapshots 5..8, long press, BPM, DSP display   src/build_tap.py
  4. the Global Settings section "Extra Features"                         src/menu_xl.py (HXtra's settings engine)
Intermediate files go to build/ (kept with --keep). Never share a built .hxf: it contains Line 6's firmware.
"""
import hashlib
import os
import subprocess
import sys

VERSION = '1.1'                                     # Stomp DXL's version: 1.1, 1.2... for fixes, 2.0 for a big change
ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, 'src')
STOCK_MD5 = '329e3a26d60d3de1988b6785fa833ee1'      # HX_Stomp_XL_v3.80.0_0x103966115.hxf


def md5(path):
    with open(path, 'rb') as f:
        return hashlib.md5(f.read()).hexdigest()


def run(*args, cwd=ROOT):
    env = dict(os.environ, PYTHONUTF8='1')
    print(f'\n=== {os.path.basename(args[0])}', flush=True)
    r = subprocess.run([sys.executable, *args], cwd=cwd, env=env)
    if r.returncode:
        sys.exit(f'build: step failed ({os.path.basename(args[0])}, exit {r.returncode})')


def main():
    argv = sys.argv[1:]
    keep = '--keep' in argv
    out = os.path.abspath(argv[argv.index('-o') + 1]) if '-o' in argv else \
        os.path.join(ROOT, 'build', f'HX_Stomp_XL_v3.80.0_Stomp-DXL_v{VERSION}.hxf')
    args = [a for i, a in enumerate(argv) if not a.startswith('--') and a != '-o' and (i == 0 or argv[i - 1] != '-o')]
    if len(args) != 1:
        sys.exit(__doc__)
    stock = os.path.abspath(args[0])
    if md5(stock) != STOCK_MD5:
        sys.exit(f'{stock}: not the stock HX Stomp XL 3.80.0 firmware (MD5 {md5(stock)}, want {STOCK_MD5})')
    sys.path.insert(0, SRC)
    from e0 import HX, NAM_LITE              # third_party/hxtra, third_party/hx-stomp-nam-lite (see third_party/README.md)

    work = os.path.join(ROOT, 'build')
    os.makedirs(work, exist_ok=True)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    nam, click, tap = (os.path.join(work, f'step{i}_{n}.hxf') for i, n in ((1, 'nam'), (2, 'click'), (3, 'footswitches')))
    run(os.path.join(NAM_LITE, 'build.py'), stock, '-o', nam, *(['--no-check'] if '--no-check' in argv else []),
        cwd=NAM_LITE)                       # (--no-check: skip its kernel's simulator check, as the web page does)
    run(os.path.join(HX, 'tools', 'patch_click.py'), nam, click)
    run(os.path.join(SRC, 'build_tap.py'), click, tap, cwd=SRC)
    run(os.path.join(SRC, 'menu_xl.py'), tap, out, cwd=SRC)
    if not keep:
        for f in (nam, click, tap):
            os.remove(f)
    print(f'\nDone: Stomp DXL v{VERSION} for the HX Stomp XL 3.80.0\n{out}\nMD5 {md5(out)}\n'
          'Install it with Line 6 Updater (Choose File); read README.md first (backup, recovery).')


if __name__ == '__main__':
    main()
