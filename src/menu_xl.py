#!/usr/bin/env python3
"""menu_xl.py - HXtra's Global Settings engine (upstream/hxtra/tools/patch_menu.py, wisemandenny, GPL-3.0) on the HX Stomp XL
3.80.0: its constants swapped for the XL's (port/MENU_XL_MAP.md, every one verified), its two M4 modules taken from port/m4/menu
(the same code, XL addresses), and our own section "HXtra XL" with our settings as virtual IDs from the top of the free range.

usage: menu_xl.py BUILT.hxf OUT.hxf      (BUILT: build_tap.py's output; the engine appends after its code and images)

Our M4 modules read a setting with GET_VALUE (0x28e25c71) and the ID below: without this step (or before the hook) the ID is
unknown (r0 < 0), which they take as the default.
"""
import os
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from e0 import HX                           # noqa: E402  (third_party/hxtra or upstream/hxtra; puts its tools on sys.path:
TOOLS = os.path.join(HX, 'tools')           # the engine's own image_store, l6ia, patch_amp, m4asm, features)

import features                             # noqa: E402
import patch_amp as pa                      # noqa: E402
import patch_menu as pm                     # noqa: E402
import l6ia                                 # noqa: E402

# --- the engine's constants, Stomp -> XL (MENU_XL_MAP.md sections 1..5)
XL = dict(
    STOCK_BASE=0x28d92230,
    NAMES_LONG=0x28e2ba60, NAMES_SHORT=0x28e2c8d4,
    GET_VALUE=0x28e25c70, SETTER=0x28e25d20, SETTER_CONTEXT=0x28e0690c,
    LIMITS_TAB_LOW=0x28e24fe8, LIMITS_TAB_HIGH=0x28e24f1c, ENUM01_TARGET=0x28e25092, LIMITS_TAIL=0x28e25136,
    TEXT_FN=0x28d9a44c, TEXT_FN_CONT=0x28d9a450, STRCPY=0x28e2af78,
    PRESET_FILE_CALLS=((0x28df820a, 0x28df0d34, 'pk_serialize'), (0x28df8222, 0x28df0c1c, 'pk_toc'),
                       (0x28df157c, 0x28df59e0, 'pk_section')),   # owned by build_tap.py: our features register no key
    VIRTUAL_HOOKS={'get': (0x28e25c70, bytes.fromhex('b0f5bf7f')), 'limits': (0x28e266ac, bytes.fromhex('cb2808b5')),
                   'class': (0x28e2667c, bytes.fromhex('cb2805d9')), 'label': (0x28d9a324, bytes.fromhex('f0b5bd28'))},
    NAV_CMP=0x28dd4c12, NAV_WRAP=0x28dd4c58,
    ARRAYS={'pages': (0x28e41c2c, (0x28dd444c, 0x28dd4eb8)), 'vals': (0x28e41c5c, (0x28dd4458, 0x28dd453c)),
            'names': (0x28e41c74, (0x28dd4454, 0x28dd4534))},
    STRIP_DIM=0x28e41c9c, STRIP_LIT=0x28e41ccc, STRIP_X=0x28e41cb4,
    STRIP_LOOPS={
        0x28dd4f9e: (bytes.fromhex('7379a3420cbf58f8241057f824102846013455f016ff062c05f12405f0d1'), 0x28dd4fbc),
        0x28dd5004: (bytes.fromhex('00e07179a1420cbf58f8241057f824102846013455f0e2fe062c05f12405f0d1'), 0x28dd5024),
        0x28dd50d8: (bytes.fromhex('7379a3420cbf58f8241057f824102846013455f079fe062c05f12405f0d1'), 0x28dd50f6),
        0x28dd512e: (bytes.fromhex('7379a3420cbf58f8241057f824102846013455f04efe062c05f12405f0d1'), 0x28dd50f6)},
    STOCK_CATEGORIES={'Ins/Outs': (0, 0x28e41c00), 'Footswitches': (2, 0x28e41bec), 'Displays': (5, 0x28e41bdc)},
    SITES={'lookup': (0x28dd4102, 3, 3, 2, 0x28dd4106, 0x28dd4170, 0x28dd4114),
           'touch': (0x28dd45f4, 4, 3, 2, 0x28dd45f8, 0x28dd4624, 0x28dd4680),
           'touch0': (0x28dd46da, 4, 2, 3, 0x28dd46de, 0x28dd4790, 0x28dd46f4),
           'click': (0x28dd4918, 3, 3, 2, 0x28dd491c, 0x28dd496c, 0x28dd492a),
           'turn': (0x28dd4a08, 4, 3, 2, 0x28dd4a0c, 0x28dd4a3e, 0x28dd4a46)},
)
MODULES = {'src/m4/strip.s': os.path.join(HERE, 'm4', 'menu', 'strip_xl.s'),
           'src/m4/virtual_settings.s': os.path.join(HERE, 'm4', 'menu', 'virtual_settings_xl.s')}

# --- our section: settings as virtual IDs from the top (MENU_XL_MAP.md 9.2), all in container 116
FEATURE = 'hxtra_xl'
TITLE = 'Extra Features'        # (user, 2026-11-29: not "HXtra XL", the user is not affiliated with HXtra's author)
# (a label's last line shows on top: b'Hold\nMode FS' reads "Mode FS" over "Hold"). Chain On/Off (0xf7, bits 8..9) was tried
# in test 77 and dropped (user, 2026-11-29: it only left a black line): its bits stay unused.
SETTINGS = (
    features.Setting('mode_switch', b'Switch\nMODE', (b'HOLD', b'PRESS')),  # tap_combo.s tc_mode_stock: the MODE switch
    # gives MODE on its hold (a stomp, FS7, on its press) or on its press as stock (user's wording, 2026-11-29: HOLD /
    # PRESS; "FS7" in the label was unclear, the switch is printed MODE); the slot shows about 7 characters
    # (test 78 offered FS1..FS7 for the MODE hold; user, 2026-11-29: others would rather give MODE back its own press)
    # DSP Usage Display (dsp_meter_xl.s dm_read_settings), as HXtra's dsp_meter settings and on its IDs (container 107)
    features.Setting('dsp_total', b'Total\nDSP', (b'On', b'Off')),   # the Small total; Large dropped (user, 2026-11-29)
    features.Setting('dsp_blocks', b'Blocks\nDSP Edit', (b'On', b'Off')),
    features.Setting('dsp_browser', b'Browser\nDSP Model', (b'On', b'Off')),
)   # (a default snapshot colour, 0xf8 bits 4..7, was tried in test 79 and dropped: user, 2026-11-29; its bits stay unused)
IDS = {f'{FEATURE}.mode_switch': 0xf9, f'{FEATURE}.dsp_blocks': 0xe3, f'{FEATURE}.dsp_total': 0xe4,
       f'{FEATURE}.dsp_browser': 0xe5}
PACKING = {0xf9: (116, 0, 4), 0xe3: (107, 4, 4), 0xe4: (107, 8, 4), 0xe5: (107, 12, 4)}   # setting_ids.VIRTUAL's DSP fields


def section():
    m = types.ModuleType(f'xl.{FEATURE}')
    m.SETTINGS, m.TITLE, m.ICON = SETTINGS, TITLE, 'Icon_Favorite'   # the favourites' star (user, 2026-11-29)
    return m


def xl_engine():
    for k, v in XL.items():
        if not hasattr(pm, k):
            raise SystemExit(f'menu_xl: patch_menu has no {k}: the engine changed')
        setattr(pm, k, v)
    pm.ICONS['Icon_Favorite'] = 0x87        # Entry 7 index of the XL 3.80.0 (26 x 25), checked below by name
    stock_module = pm.Patch.module

    def module(self, path, inc=None):
        if path not in MODULES:
            raise SystemExit(f'menu_xl: no XL copy of {path}')
        saved, pm.ROOT = pm.ROOT, '/'
        try:
            return stock_module(self, MODULES[path], inc)
        finally:
            pm.ROOT = saved
    pm.Patch.module = module


def menu_xl(l6ia_bytes, log=print):
    xl_engine()
    import image_store
    names = image_store.names(pa.get_entry_swapped(l6ia_bytes, 7))
    for name, idx in pm.ICONS.items():
        if names[idx] != name.encode():
            raise SystemExit(f'menu_xl: image {idx:#x} is {names[idx]!r}, not {name}')
    entries, on = pm.menu_entries(lambda n: pa.get_entry_swapped(l6ia_bytes, n), mods=[section()], env={}, ids=IDS,
                                  virtual=PACKING)
    new, _, _ = l6ia.rebuild_archive(l6ia_bytes, entries)
    log(f'[+] menu: section "{TITLE}" ({", ".join(s.key for s in SETTINGS)}), entries {sorted(entries)}')
    return new


def main():
    src, out = [a for a in sys.argv[1:] if not a.startswith('--')]
    data, is_hxf = pa.load_l6ia_from_any(src)
    if not is_hxf:
        raise SystemExit('menu_xl: give a .hxf (build_tap.py output)')
    pa.save_l6ia_to_any(menu_xl(data), out, donor_hxf=src)
    print(f'[+] wrote {out}')


if __name__ == '__main__':
    main()
