"""Map HX Stomp 3.80.0 Entry 0 addresses to the HX Stomp XL 3.80.0.

Code/const addresses: anchored by unique 24-byte windows shared by both builds
(piecewise-constant delta), then checked against the bytes at the address.
RAM / bss addresses: voted from literal-pool words that hold them in the Stomp
code, read at the mapped place in the XL code.

usage: xlmap.py STOMP.hxf XL.hxf ADDR_SOURCES... -o map.json
"""
import sys, os, re, json, struct, bisect, collections, argparse
from e0 import Image

W = 24
STEP = 16


def anchors(S, X):
    s0, s1, sp = S.code; x0, x1, xp = X.code
    sb, xb = S.seg_bytes(S.code), X.seg_bytes(X.code)
    # windows in XL: key -> offset, or -1 when not unique
    xi = {}
    for o in range(0, len(xb) - W, 2):
        k = xb[o:o + W]
        xi[k] = -1 if k in xi else o
    si = collections.Counter(sb[o:o + W] for o in range(0, len(sb) - W, 2))
    pairs = []
    for o in range(0, len(sb) - W, STEP):
        k = sb[o:o + W]
        if si[k] == 1 and xi.get(k, -1) >= 0 and len(set(k)) > 6:
            pairs.append((o, xi[k]))
    # keep the longest increasing chain (by XL offset)
    tails, prev, idx = [], [-1] * len(pairs), []
    for i, (_, xo) in enumerate(pairs):
        j = bisect.bisect_left(tails, xo)
        if j == len(tails):
            tails.append(xo); idx.append(i)
        else:
            tails[j] = xo; idx[j] = i
        prev[i] = idx[j - 1] if j else -1
    chain, i = [], idx[-1] if idx else -1
    while i >= 0:
        chain.append(pairs[i]); i = prev[i]
    chain.reverse()
    return [(s0 + a, x0 + b) for a, b in chain]


def bl_target(h1, h2, pc):
    """Target of a Thumb-2 BL / B.W (T4) at pc, or None."""
    if (h1 & 0xF800) != 0xF000 or (h2 & 0xD000) not in (0xD000, 0x9000):
        return None
    s = (h1 >> 10) & 1
    j1, j2 = (h2 >> 13) & 1, (h2 >> 11) & 1
    i1, i2 = 1 - (j1 ^ s), 1 - (j2 ^ s)
    imm = (s << 24) | (i1 << 23) | (i2 << 22) | ((h1 & 0x3FF) << 12) | ((h2 & 0x7FF) << 1)
    if s:
        imm -= 1 << 25
    return pc + 4 + imm


def calls(img):
    """target -> [call sites] for every BL / B.W in the code segment."""
    d0, _, _ = img.code
    b = img.seg_bytes(img.code)
    hw = struct.unpack(f'<{len(b) // 2}H', b[:len(b) // 2 * 2])
    out = collections.defaultdict(list)
    for i in range(len(hw) - 1):
        t = bl_target(hw[i], hw[i + 1], d0 + 2 * i)
        if t is not None:
            out[t].append(d0 + 2 * i)
    return out


class Mapper:
    def __init__(self, S, X):
        self.S, self.X = S, X
        self.anc = anchors(S, X)
        self.keys = [a for a, _ in self.anc]
        self.scalls = calls(S)

    def by_callers(self, a):
        """Vote on a function's XL address from the BL sites that call it."""
        t = a & ~1
        votes = collections.Counter()
        for site in self.scalls.get(t, [])[:40]:
            x, why = self._code(site)
            if x is None or not why.startswith('high'):
                continue
            b = self.X.read(x, 4)
            h1, h2 = struct.unpack('<2H', b)
            xt = bl_target(h1, h2, x)
            if xt is not None:
                votes[xt | (a & 1)] += 1
        if not votes:
            return None, None
        (v, n), *rest = votes.most_common()
        tot = sum(votes.values())
        conf = 'high' if n >= 2 and n / tot >= 0.8 else 'med' if n / tot >= 0.6 else 'low'
        return v, f'{conf} callers {n}/{tot}'

    def code(self, a):
        x, why = self._code(a)
        if x is None or why.startswith('high'):
            return x, why
        v, w2 = self.by_callers(a)
        if v is not None and (w2.startswith('high') or (w2.startswith('med') and not why.startswith('med'))):
            return v, w2
        return x, why

    def _code(self, a):
        """XL address of Stomp code-segment address a, or (None, why)."""
        s0, s1, _ = self.S.code
        if not (s0 <= a < s1):
            return None, 'not in code segment'
        i = bisect.bisect_right(self.keys, a)
        cands = []
        for j in (i - 1, i):
            if 0 <= j < len(self.anc):
                sa, xa = self.anc[j]
                cands.append((abs(a - sa), xa - sa))
        cands.sort()
        best = None
        for dist, d in cands:
            sc = self.score(a, a + d)
            if best is None or sc > best[0]:
                best = (sc, a + d, dist)
        sc, x, dist = best
        # agree with both neighbours?
        both = len({d for _, d in cands}) == 1
        if sc >= 0.9:
            return x, f'{"high" if both else "med"} score={sc:.2f} anchor_dist={dist:#x}'
        # local search around the prediction, with a wider window
        res = []
        for dx in range(-0x1800, 0x1800, 2):
            s2 = self.score(a, x + dx, 48)
            if s2 >= 0.6:
                res.append((s2, x + dx))
        res.sort(reverse=True)
        if res:
            s1, x1 = res[0]
            second = next((s for s, xx in res[1:] if abs(xx - x1) > 8), 0.0)
            if s1 >= 0.85 and s1 - second >= 0.1:
                return x1, f'{"high" if s1 >= 0.95 else "med"} search score={s1:.2f} next={second:.2f}'
            return x1, f'low search score={s1:.2f} next={second:.2f}'
        return x, f'low score={sc:.2f} anchor_dist={dist:#x}'

    def score(self, a, x, n=32):
        """Share of halfwords that agree around a / x, counting relocated
        BL/B.W pairs and pointer-looking literal words as agreeing."""
        a &= ~1; x &= ~1
        sb, xb = self.S.read(a - n, 2 * n), self.X.read(x - n, 2 * n)
        if sb is None or xb is None:
            sb, xb = self.S.read(a, n), self.X.read(x, n)
            if sb is None or xb is None:
                return 0.0
        hs = struct.unpack(f'<{len(sb) // 2}H', sb)
        hx = struct.unpack(f'<{len(xb) // 2}H', xb)
        ok, i, N = 0, 0, len(hs)
        while i < N:
            if hs[i] == hx[i]:
                ok += 1; i += 1; continue
            if i + 1 < N:
                bl_s = (hs[i] & 0xF800) == 0xF000 and (hs[i + 1] & 0xC000) == 0xC000
                bl_x = (hx[i] & 0xF800) == 0xF000 and (hx[i + 1] & 0xC000) == 0xC000
                ws, wx = hs[i] | hs[i + 1] << 16, hx[i] | hx[i + 1] << 16
                ptr = (ws >> 24) == (wx >> 24) and (ws >> 24) in (0x28, 0x10, 0x20, 0x14, 0x40) and abs(ws - wx) < 0x80000
                movw = (hs[i] & 0xFBF0) == 0xF240 and (hx[i] & 0xFBF0) == 0xF240 and (hs[i + 1] & 0x0F00) == (hx[i + 1] & 0x0F00)
                movt = (hs[i] & 0xFBF0) == 0xF2C0 and (hx[i] & 0xFBF0) == 0xF2C0 and (hs[i + 1] & 0x0F00) == (hx[i + 1] & 0x0F00)
                if (bl_s and bl_x) or ptr or movw or movt:
                    ok += 2; i += 2; continue
            i += 1
        return ok / N

    def literal(self, a):
        """Vote on the XL value of a Stomp RAM/bss address from literal words in the code."""
        s0, s1, _ = self.S.code
        sb = self.S.seg_bytes(self.S.code)
        votes = collections.Counter()
        needle = struct.pack('<I', a)
        o = sb.find(needle)
        while o >= 0:
            if o % 4 == 0:
                x, why = self._code(s0 + o)
                if x is not None and why.startswith(('high', 'med')):
                    v = self.X.u32(x)
                    if v is not None:
                        votes[v] += 1
            o = sb.find(needle, o + 1)
        if not votes:
            return None, 'no literal reference'
        (v, n), *rest = votes.most_common()
        conf = 'high' if n >= 2 and not rest else 'med' if not rest else 'low'
        return v, f'{conf} literal votes={dict(votes.most_common(4))}'

    def map(self, a):
        x, why = self.code(a)
        if x is not None:
            return x, 'code ' + why
        if self.S.foff(a) is not None and not (0x28000000 <= a < 0x28d00000):
            return None, 'in a non-code segment (map by hand)'
        v, why = self.literal(a)
        if v is not None:
            return v, 'data ' + why
        # an offset into a struct: try the nearest literal below (within 0x100)
        for k in range(4, 0x100, 4):
            v, why = self.literal(a - k)
            if v is not None and why.startswith('data') is False and v is not None:
                return v + k, f'data base-{k:#x} ' + why
        return None, 'unresolved'


def collect(paths):
    pat = re.compile(r'0x(28[0-9a-fA-F]{6})\b')
    found = collections.defaultdict(set)
    for p in paths:
        for root, _, files in (os.walk(p) if os.path.isdir(p) else [(os.path.dirname(p), None, [os.path.basename(p)])]):
            for f in files:
                if f.startswith(('effects', 'kit_', 'hxf_ram', 'test_effects', 'patch_amp')):
                    continue   # HX Effects / Helix kit / RAM loader addresses, not the Stomp app
                if f.endswith(('.py', '.s', '.S', '.inc', '.md')) or f == os.path.basename(p):
                    fp = os.path.join(root, f)
                    for m in pat.finditer(open(fp, encoding='utf-8', errors='replace').read()):
                        found[int(m.group(1), 16)].add(os.path.relpath(fp, os.path.dirname(paths[0])))
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('stomp'); ap.add_argument('xl'); ap.add_argument('src', nargs='+')
    ap.add_argument('-o', default='map.json')
    a = ap.parse_args()
    S, X = Image(a.stomp), Image(a.xl)
    m = Mapper(S, X)
    print(f'anchors: {len(m.anc)}')
    deltas = collections.Counter(x - s for s, x in m.anc)
    print('distinct deltas:', len(deltas), 'top:', [(hex(d), n) for d, n in deltas.most_common(6)])
    addrs = collect(a.src)
    out, stats = {}, collections.Counter()
    for addr in sorted(addrs):
        x, why = m.map(addr)
        conf = why.split()[1] if x is not None else 'none'
        stats[(why.split()[0], conf)] += 1
        out[f'{addr:#010x}'] = {'xl': None if x is None else f'{x:#010x}', 'why': why, 'used_in': sorted(addrs[addr])}
    json.dump(out, open(a.o, 'w'), indent=1)
    print('addresses:', len(addrs))
    for k, n in sorted(stats.items()):
        print('  ', k, n)
    per = collections.defaultdict(collections.Counter)
    for k, v in out.items():
        conf = 'none' if v['xl'] is None else v['why'].split()[1]
        conf = conf if conf in ('high', 'med', 'low', 'none') else 'med'
        for f in v['used_in']:
            per[os.path.basename(f)][conf] += 1
    print('\nper file (high/med/low/none):')
    for f in sorted(per):
        c = per[f]
        print(f'   {f:28} {c["high"]:4} {c["med"]:4} {c["low"]:4} {c["none"]:4}')


if __name__ == '__main__':
    main()
