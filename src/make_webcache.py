#!/usr/bin/env python3
"""make_webcache.py - the web page's cache (web/webcache.json) and its copy of the GPL-3.0 tools it runs (web/vendor/).

usage: python src/make_webcache.py HX_Stomp_XL_v3.80.0_0x103966115.hxf

Run it after any change to src/ or to third_party/, before publishing: the page builds with these files, not the ones it
finds beside it. Three steps:
  1. build.py with STOMP_DXL_RECORD set: the M4 modules (clang), the code sites (capstone) and the pictures drawn with the
     font are recorded (src/webcache.py), and every file the build reads is listed;
  2. web/webcache.json: those results, the file list, the output's MD5; web/vendor/: the third_party files on the list;
  3. build.py again from the cache alone (no clang, no capstone, no font): the same MD5, or it fails.
Nothing from the stock file goes into web/: only addresses, our M4 code and our pictures.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
WEB = os.path.join(ROOT, 'web')
VENDOR = os.path.join(WEB, 'vendor')
sys.path[:0] = [os.path.join(ROOT, 'src'), ROOT]

# every Python process of the build (build.py's steps and nam-lite's own) lists the files it opens for reading
AUDIT = '''import atexit, os, sys
_log, _seen, _busy = os.environ.get('STOMP_DXL_FILES'), set(), [False]
def _hook(event, args):
    if event == 'open' and not _busy[0] and isinstance(args[0], str):
        mode = args[1] if len(args) > 1 else 'r'
        if mode is None or (isinstance(mode, str) and 'r' in mode and '+' not in mode) or (isinstance(mode, int) and not mode & 3):
            _seen.add(os.path.abspath(args[0]))
def _write():
    _busy[0] = True
    for m in list(sys.modules.values()):    # modules loaded from __pycache__ open no source
        f = getattr(m, '__file__', None)
        if f and f.endswith('.py'):
            _seen.add(os.path.abspath(f))
    with open(_log, 'a', encoding='utf-8') as f:
        f.write(''.join(p + '\\n' for p in sorted(_seen)))
if _log:
    sys.addaudithook(_hook)
    atexit.register(_write)
'''
# files of the dependencies the page runs itself: nam-lite's .nam -> .wav converter (web/index.html, step 4), and HXtra's
# RAM run: its WebUSB driver and its RAM loader (HXtra's own program, src/ramboot, already published in its repository)
PAGE_ASSETS = (('hx-stomp-nam-lite', 'web/nam2ir-core.js'), ('hxtra', 'web/ramrun.js'),
               ('hxtra', 'tools/ramboot/firmware-ramboot.dfu'))
# files the page's worker runs besides the build (not read by build.py): the RAM run's plan
WORKER_EXTRA = (('hxtra', 'tools/hxf_ram.py'), ('hxtra', 'tools/ramboot/ramboot-hook.bin'))   # (the hook: HXtra's own
#                                                                       704-byte program, src/ramboot/ramboot_hook.c)
# the cache's check: a capstone that cannot load, and no clang
NO_CAPSTONE = 'raise ImportError("no capstone in the web build")\n'


def md5(path):
    return hashlib.md5(open(path, 'rb').read()).hexdigest()


def build(stock, out, env):
    r = subprocess.run([sys.executable, os.path.join(ROOT, 'build.py'), stock, '-o', out, '--no-check'],
                       env=dict(os.environ, PYTHONUTF8='1', **env))
    if r.returncode:
        sys.exit(f'make_webcache: build failed (exit {r.returncode})')


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    stock = os.path.abspath(sys.argv[1])
    import webcache
    from e0 import HX, NAM_LITE
    deps = {os.path.normpath(HX): 'hxtra', os.path.normpath(NAM_LITE): 'hx-stomp-nam-lite'}
    with tempfile.TemporaryDirectory() as tmp:
        site = os.path.join(tmp, 'site')
        os.makedirs(site)
        open(os.path.join(site, 'sitecustomize.py'), 'w').write(AUDIT)
        rec, files, out = (os.path.join(tmp, n) for n in ('webcache.json', 'files.txt', 'recorded.hxf'))
        print('=== 1. recording build')
        start = time.time() - 2
        build(stock, out, {'STOMP_DXL_RECORD': rec, 'STOMP_DXL_FILES': files, 'PYTHONPATH': site})
        cache = json.load(open(rec))
        want = md5(out)

        # the files the page needs: ours under src/ (it fetches them from the repository), the dependencies' (copied)
        ours, theirs = set(), set()
        for p in open(files, encoding='utf-8').read().split('\n'):
            p = os.path.normpath(p)
            if not p or not os.path.isfile(p) or '__pycache__' in p or p.endswith('.pyc'):
                continue
            if os.path.getmtime(p) >= start or f'{os.sep}build{os.sep}' in p:
                continue                            # written by the build and read back (nam-lite's build/nam_lite.l6ia:
                #                                     Line 6's firmware, never published)
            for base, name in deps.items():
                if p.startswith(base + os.sep):
                    theirs.add((name, os.path.relpath(p, base).replace(os.sep, '/')))
                    break
            else:
                if p.startswith(os.path.join(ROOT, 'src') + os.sep):
                    ours.add(os.path.relpath(p, ROOT).replace(os.sep, '/'))
        for d, _, names in os.walk(webcache.M4):        # the whole of src/m4: webcache checks it (m4_digest)
            ours.update(os.path.relpath(os.path.join(d, n), ROOT).replace(os.sep, '/') for n in names
                        if n.endswith(('.s', '.inc')))
        # the step scripts the page runs: always listed, even if edited just before this run (mtime filter above)
        ours.update(f'src/{n}' for n in ('build_tap.py', 'menu_xl.py', 'model_codes.txt')
                    if os.path.isfile(os.path.join(ROOT, 'src', n)))
        theirs.update(WORKER_EXTRA)
        for name in set(deps.values()):
            for lic in ('LICENSE', 'LICENSE.md', 'COPYING'):
                base = next(b for b, n in deps.items() if n == name)
                if os.path.exists(os.path.join(base, lic)):
                    theirs.add((name, lic))

        print('=== 2. web/webcache.json, web/vendor/')
        for name in set(deps.values()):             # (web/vendor/README.md stays)
            if os.path.isdir(os.path.join(VENDOR, name)):
                shutil.rmtree(os.path.join(VENDOR, name))
        for name, rel in sorted(theirs):
            base = next(b for b, n in deps.items() if n == name)
            if ((rel.endswith(('.hxf', '.l6ia', '.dfu', '.bin')) and (name, rel) not in WORKER_EXTRA)
                    or os.path.getsize(os.path.join(base, rel)) > 1 << 20):
                sys.exit(f'make_webcache: {name}/{rel} looks like firmware data, not a source: refusing to copy it')
            dst = os.path.join(VENDOR, name, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(os.path.join(base, rel), dst)
        for name, rel in PAGE_ASSETS:                # run by the page itself, not by the build
            base = next(b for b, n in deps.items() if n == name)
            dst = os.path.join(VENDOR, name, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(os.path.join(base, rel), dst)
        from build import VERSION, STOCK_MD5
        cache.update(version=VERSION, stock_md5=STOCK_MD5, md5=want, m4=webcache.m4_digest(),
                     files={'src': sorted(ours), 'vendor': sorted(f'{n}/{r}' for n, r in theirs)})
        os.makedirs(WEB, exist_ok=True)
        with open(os.path.join(WEB, 'webcache.json'), 'w', newline='\n') as f:
            json.dump(cache, f, sort_keys=True, separators=(',', ':'))
        print(f'{len(cache.get("modules", {}))} M4 modules, {len(cache.get("sites", {}))} site lists, '
              f'{len(cache.get("pictures", {}))} pictures; {len(ours)} files of ours, {len(theirs)} vendored')

        print('=== 3. build from the cache alone')
        nocap = os.path.join(tmp, 'nocap')
        os.makedirs(nocap)
        open(os.path.join(nocap, 'capstone.py'), 'w').write(NO_CAPSTONE)
        out2 = os.path.join(tmp, 'web.hxf')
        build(stock, out2, {'STOMP_DXL_WEBCACHE': os.path.join(WEB, 'webcache.json'), 'PYTHONPATH': nocap,
                            'HX_CLANG': os.path.join(tmp, 'no-clang')})
        got = md5(out2)
        if got != want:
            sys.exit(f'make_webcache: the cache build gives MD5 {got}, the full build {want}')
        print(f'\nweb/webcache.json ready: Stomp DXL v{VERSION}, MD5 {want} (same from the cache alone)')


if __name__ == '__main__':
    main()
