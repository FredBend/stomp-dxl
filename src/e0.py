"""Load Entry 0 (the Cortex-M4 application) of an HX Stomp / XL 3.80.0 .hxf as a virtual-address image."""
import os, sys, struct, zlib, bisect, functools

def dependency(name, env):
    """A GPL-3.0 project this build uses: $env, else ../third_party/<name> (the repository's layout), else
    ../upstream/<name> (the development tree)."""
    if os.environ.get(env):
        return os.environ[env]
    here = os.path.dirname(os.path.abspath(__file__))
    for base in ('third_party', 'upstream'):
        p = os.path.join(here, '..', base, name)
        if os.path.isdir(p):
            return os.path.normpath(p)
    raise SystemExit(f'{name} not found: clone it into third_party/{name} (see third_party/README.md) or set {env}')


HX = dependency('hxtra', 'HXTRA')                         # github.com/wisemandenny/hxtra
NAM_LITE = dependency('hx-stomp-nam-lite', 'NAM_LITE')     # github.com/nocaseguy/hx-stomp-nam-lite
sys.path[:0] = [os.path.join(HX, 'tools')]
WIN_CLANG = r'C:\Program Files\LLVM\bin\clang.exe'      # LLVM's Windows installer; elsewhere m4asm's default, or $HX_CLANG
if 'HX_CLANG' not in os.environ and os.name == 'nt' and os.path.exists(WIN_CLANG):
    os.environ['HX_CLANG'] = WIN_CLANG
import l6ia            # noqa: E402
import patch_amp as kp  # noqa: E402
import webcache         # noqa: E402  (the web page's build: M4 modules from its cache, no clang)
webcache.hook_m4()


def l6ia_of(hxf):
    raw = open(hxf, 'rb').read()
    pos, data = 12, None
    while pos + 8 <= len(raw):
        cid, ln = raw[pos:pos + 4], struct.unpack('>I', raw[pos + 4:pos + 8])[0]
        if cid == b'data':
            data = raw[pos + 8:pos + 8 + ln]
        pos += 8 + ln + (ln & 1)
    return zlib.decompress(data)


class Image:
    def __init__(self, hxf):
        self.l6ia = l6ia_of(hxf)
        self.e0 = kp.get_entry_swapped(self.l6ia, 0)
        self.segs = kp._parse_e0_segments(self.e0)
        # (dst, end, file offset)
        self.map = sorted((d, d + n, p) for _, p, n, d, _ in self.segs if n)
        self.code = max(self.map, key=lambda s: s[1] - s[0])   # the big code segment
        self.base = self.segs[6][3]

    def foff(self, va, n=1):
        for d, e, p in self.map:
            if d <= va and va + n <= e:
                return p + va - d
        return None

    def read(self, va, n):
        o = self.foff(va, n)
        return None if o is None else bytes(self.e0[o:o + n])

    def u32(self, va):
        b = self.read(va, 4)
        return None if b is None else struct.unpack('<I', b)[0]

    def seg_bytes(self, seg):
        d, e, p = seg
        return bytes(self.e0[p:p + e - d])

    def describe(self):
        return [(hex(d), hex(e), hex(e - d)) for d, e, p in self.map]
