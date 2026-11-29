"""webcache.py - what the build takes from tools a browser lacks (clang, capstone, a system font), pinned for the web page.

  STOMP_DXL_RECORD=FILE     a desktop build computes as usual and records each result in FILE (src/make_webcache.py)
  STOMP_DXL_WEBCACHE=FILE   the build reads them from FILE instead (the web page; make_webcache.py checks it gives the
                            same .hxf, byte for byte)

FILE holds only what this project makes, never Line 6 data: the M4 modules assembled from src/m4 ('modules', in m4asm's
HX_M4_CACHE format), the code addresses found with capstone in the stock file ('sites'), and the pictures drawn with the
font: the snapshot badges and the masks of the digits 5..8 ('pictures').
"""
import base64
import json
import os
import zlib

RECORD = os.environ.get('STOMP_DXL_RECORD')
USE = os.environ.get('STOMP_DXL_WEBCACHE')
_cache = None


def _load():
    global _cache
    if _cache is None:
        with open(USE) as f:
            _cache = json.load(f)
    return _cache


def _record(section, key, value):
    data = {}
    if os.path.exists(RECORD):
        with open(RECORD) as f:
            data = json.load(f)
    data.setdefault(section, {})[key] = value
    with open(RECORD, 'w') as f:
        json.dump(data, f, sort_keys=True)


def pinned(section, key, compute, encode=lambda v: v, decode=lambda v: v):
    """compute(), recorded under section/key when recording; the recorded value when the build runs from the cache."""
    if USE:
        got = _load().get(section, {}).get(key)
        if got is None:
            raise SystemExit(f'webcache: {USE} has no {section} "{key}": it is another version\'s, or the sources '
                             'changed since it was made (run src/make_webcache.py)')
        return decode(got)
    value = compute()
    if RECORD:
        _record(section, key, encode(value))
    return value


def pack_bytes(b):
    return base64.b64encode(zlib.compress(bytes(b), 9)).decode()


def unpack_bytes(s):
    return zlib.decompress(base64.b64decode(s))


def pinned_bytes(section, key, compute):
    return pinned(section, key, compute, pack_bytes, unpack_bytes)


M4 = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'm4')


def m4_digest():
    """Every M4 source of src/m4, by name: m4asm's key covers a module and its include folders, not the files it .includes
    from beside it (box_chain.s...), so the cache is checked against the whole folder."""
    import hashlib
    h = hashlib.sha256()
    for d, dirs, files in sorted(os.walk(M4)):
        dirs.sort()
        for n in sorted(f for f in files if f.endswith(('.s', '.inc'))):
            data = open(os.path.join(d, n), 'rb').read().replace(b'\r\n', b'\n')
            h.update(f'{os.path.relpath(os.path.join(d, n), M4)}\0{len(data)}\0'.replace(os.sep, '/').encode() + data)
    return h.hexdigest()


def _inputs(src, include):
    """What m4asm.key hashes, file by file: {name: [sha256, first 300 bytes when short]} (a cache miss's diagnosis)."""
    import hashlib
    import m4asm
    files = [(os.path.basename(src), src)]
    for i, d in enumerate(include):
        files += [(f'{i}/{n}', os.path.join(d, n)) for n in sorted(os.listdir(d)) if n.endswith(m4asm.SOURCE_TYPES)]
    out = {}
    for name, path in files:
        data = open(path, 'rb').read().replace(b'\r\n', b'\n')
        out[name] =[hashlib.sha256(data).hexdigest()[:16], data[:300].decode('latin-1') if len(data) < 2000 else '']
    return out


def lf_key(src, include):
    """m4asm.key of the same files with LF line ends: the .inc files the build writes get CRLF on Windows (text mode),
    LF in the browser; clang reads both alike, the key would not."""
    import shutil
    import tempfile
    import m4asm

    def copy(path, dst):
        with open(path, 'rb') as f:
            data = f.read()
        with open(dst, 'wb') as f:
            f.write(data.replace(b'\r\n', b'\n'))
    with tempfile.TemporaryDirectory() as t:
        s = os.path.join(t, 's')
        os.makedirs(s)
        copy(src, os.path.join(s, os.path.basename(src)))
        dirs = []
        for i, d in enumerate(include):
            nd = os.path.join(t, str(i))
            os.makedirs(nd)
            for n in os.listdir(d):
                if os.path.isfile(os.path.join(d, n)):
                    copy(os.path.join(d, n), os.path.join(nd, n))
            dirs.append(nd)
        return m4asm.key(os.path.join(s, os.path.basename(src)), dirs)


def hook_m4():
    """m4asm through the cache: its own HX_M4_CACHE when reading, a wrapper that records each module when recording."""
    if USE:
        if _load().get('m4') != m4_digest():
            raise SystemExit(f'webcache: {USE} was made from other M4 sources than src/m4: run src/make_webcache.py')
        import m4asm
        if getattr(m4asm.assemble_module, 'checked', False):
            return

        def assemble_module(src, include=()):
            hit = _load().get('modules', {}).get(lf_key(src, include))
            if hit is not None:
                return bytes.fromhex(hit['code']), hit['symbols']
            have = _inputs(src, include)        # say which input differs from the recorded build's
            for v in _load().get('modules', {}).values():
                if v.get('source') == os.path.basename(src):
                    want = v.get('inputs', {})
                    for n in sorted(set(have) | set(want)):
                        if have.get(n, (None,))[0] != want.get(n, (None,))[0]:
                            print(f'webcache: {n} differs: here {have.get(n)}, recorded {want.get(n)}')
            raise SystemExit(f'webcache: {USE} has no code for {os.path.basename(src)} with these inputs: run '
                             'src/make_webcache.py')
        assemble_module.checked = True
        m4asm.assemble_module = assemble_module
    elif RECORD:
        import m4asm
        if getattr(m4asm.assemble_module, 'recording', False):
            return
        stock = m4asm.assemble_module

        def assemble_module(src, include=()):
            code, symbols = stock(src, include)
            _record('modules', lf_key(src, include), {'code': code.hex(), 'symbols': symbols,
                                                         'source': os.path.basename(src),
                                                         'inputs': _inputs(src, include)})
            return code, symbols
        assemble_module.recording = True
        m4asm.assemble_module = assemble_module
