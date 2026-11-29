"""Image IDs a main-view box can take: immediates before setImage in the box code, and the IDs the Stomp colour -> image
function 0x28dca0d4 returns. Importable: box_image_ids(img) -> sorted IDs."""
import re
from webcache import pinned, USE as WEB

SET_IMAGE = 0x28e2ade0
BOX_CODE = (0x28dca900, 0x28dccf40)
COLOUR_FN = (0x28dca0d4, 0x28dca3a0)
if WEB:
    md = None                               # the web page's build: set_image_sites() comes from its cache
else:
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB | capstone.CS_MODE_MCLASS)


def box_image_ids(img):
    ids = set()
    last = None
    for i in md.disasm(img.read(*BOX_CODE[:1], BOX_CODE[1] - BOX_CODE[0]) if False else img.read(BOX_CODE[0], BOX_CODE[1] - BOX_CODE[0]), BOX_CODE[0]):
        if i.mnemonic.startswith('mov') and i.op_str.startswith('r1, #'):
            last = int(i.op_str.split('#')[1], 0)
        if i.mnemonic in ('bl', 'b.w') and i.op_str == f'#{SET_IMAGE:#x}':
            if last is not None:
                ids.add(last)
            last = None
    for i in md.disasm(img.read(COLOUR_FN[0], COLOUR_FN[1] - COLOUR_FN[0]), COLOUR_FN[0]):
        m = re.match(r'r0, #(0x[0-9a-f]+|\d+)$', i.op_str)
        if i.mnemonic.startswith('mov') and m:
            ids.add(int(m.group(1), 0))
    return sorted(ids)


def linear_range(img, lo, hi):
    """Every instruction in [lo, hi), stepping past bytes capstone cannot decode (literal pools, tables)."""
    b = img.read(lo, hi - lo)
    off = 0
    while off < len(b) - 2:
        got = False
        for i in md.disasm(b[off:], lo + off):
            got = True
            yield i
            off = i.address + i.size - lo
        if not got:
            off += 2


def set_image_sites(img, target=SET_IMAGE):
    """(address, bl | b.w) of every call of target in the box code (setImage by default)."""
    return [tuple(s) for s in pinned('sites', f'calls {target:#x}', lambda: [
        [i.address, i.mnemonic] for i in linear_range(img, *BOX_CODE)
        if i.mnemonic in ('bl', 'b.w') and i.op_str == f'#{target:#x}'])]


if __name__ == '__main__':
    import sys
    from explore import X
    from e0 import kp
    import image_store as ist
    e7, e8 = kp.get_entry_swapped(X.l6ia, 7), kp.get_entry_swapped(X.l6ia, 8)
    nm = ist.names(e7)
    for i in box_image_ids(X):
        if i < len(nm):
            im = ist.image_at(e7, e8, i)
            print(f'{i:#x} {nm[i].decode():32} {im.width}x{im.height}')
    print(len(set_image_sites(X)), 'setImage sites', sorted({m for _, m in set_image_sites(X)}))
