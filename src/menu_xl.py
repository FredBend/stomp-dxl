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
STAR_RIGHT = 3                  # px: our section's icon in the category strip, right of its slot's middle
TITLE = 'Stomp DXL'             # (user, 2026-11-29: not "HXtra XL", the user is not affiliated with HXtra's author;
                                # "Extra Features" until test 165, user 2026-12-03: the firmware's own name, where they come from)
# (a label's last line shows on top: b'Hold\nMode FS' reads "Mode FS" over "Hold"). Chain On/Off (0xf7, bits 8..9) was tried
# in test 77 and dropped (user, 2026-11-29: it only left a black line); back in v1.2 (test 136) with taller boxes.
SETTINGS = (
    # (order: user, test 315, the most used first)
    features.Setting('stomp_view', b'View\nStomp', (b'Both', b'Play', b'Classic')),   # box_chain.s tc_play: Stomp
    # mode's view: Play View always, the classic view always (VIEW then to Edit, as stock), or Both, VIEW turning Play
    # View on and off from Home (user, 2026-12-03: "Classic" over "OG Stomp", Both the default: no surprise at an update;
    # second in the section, on its first page: user, 2026-12-04, test 222)
    features.Setting('fs7_hold', b'Hold\nFS7', (b'Mode', b'FS15')),   # long_press.s lp_vfs_read: FS7's hold opens the
    # next footswitch mode (MODE Switch HOLD) or toggles virtual footswitch FS15, MIDI CC 26 (user, 2026-12-03, test 176)
    features.Setting('fs8_hold', b'Hold\nFS8', (b'Tuner', b'FS16')),  # FS8's hold opens the tuner or toggles FS16, CC 27
    features.Setting('hold_time', b'Time\nHold', (b'0.4 s', b'0.5 s', b'0.6 s', b'0.8 s', b'1.0 s'), default=4),   # long_press.s
    # lp_hold_read: how long FS1..FS8 are held for a hold (every hold of theirs, stock ones too: tuner, looper undo);
    # 1.0 s, the stock time, the default (user, 2026-12-03, test 177); lowest left, highest right (user, test 316)
    features.Setting('cancel_time', b'Time\nCancel', (b'Off',) + tuple(f'{t / 2:.1f} s'.encode() for t in range(2, 11)), default=4),
    # long_press.s lp_hold_read: a hold's cancel zone, its action on the release within this time past the hold time,
    # nothing after (user, test 315: 1 to 5 s by 0.5 s; tests 311..314 2.5 s, a reset's default)
    features.Setting('chain_row', b'Row\nChain', (b'Off', b'On')),   # box_grid.s tc_chain_on: Stomp mode's chain row; Off:
    # no chain, taller boxes (user, 2026-12-03, v1.2; second in the section, test 140). Off first, the default (0) since
    # RC8 (user, 2026-12-03: the chain matters mostly to those who use the virtual footswitches)
    features.Setting('mode_switch', b'Switch\nMODE', (b'HOLD', b'PRESS')),  # tap_combo.s tc_mode_stock: the MODE switch
    # gives MODE on its hold (a stomp, FS7, on its press) or on its press as stock (user's wording, 2026-11-29: HOLD /
    # PRESS; "FS7" in the label was unclear, the switch is printed MODE); the slot shows about 7 characters
    # (test 78 offered FS1..FS7 for the MODE hold; user, 2026-11-29: others would rather give MODE back its own press)
    features.Setting('tap_switch', b'Stomp\nTAP in', (b'On', b'Off')),  # tap_combo.s tc_tap_read: in Stomp mode (Play
    # View too), FS8 toggles its blocks and taps the tempo (On) or only toggles them (Off: no tap, no beat on its LED;
    # the tempo in Preset mode, by FS7's hold; user, 2026-12-03, a request: quick presses on an effect taken for taps;
    # the user's wording, "TAP disable in Stomp / Play View", after COMBO / STOMP read as misleading; lines 8 at most)
    features.Setting('ear_size', b'Size\nCorners', (b'Large', b'Medium', b'Small')),   # box_ear.s tc_ear_size_read:
    # the folded corners (two snapshots on a switch; a hold toggling its virtual twin), 20 / 17 / 14 px (user, 2026-12-03:
    # seen from afar, then a choice; Large first, the default)
    features.Setting('cycle_dots', b'Dots\nCycle', (b'Large', b'Small')),   # snap_dots.s tc_dots_read: Play View's
    # snapshot cycle, the waiting snapshots as rings the current one's size (Large, 16 px) or smaller (Small, 10 px)
    # (user, 2026-12-03, test 164)
    # DSP Usage Display (dsp_meter_xl.s dm_read_settings), as HXtra's dsp_meter settings and on its IDs (container 107)
    features.Setting('dsp_total', b'Total\nDSP', (b'On', b'Off')),   # the Small total; Large dropped (user, 2026-11-29)
    features.Setting('dsp_blocks', b'Blocks\nDSP Edit', (b'On', b'Off')),
    features.Setting('dsp_browser', b'Browser\nDSP Model', (b'On', b'Off')),
)   # (Play View was a setting here in tests 108..117, ID 0xf6, container 116 bits 12..15; it is the VIEW button's now,
    # user 2026-12-02: those bits stay unused)   # (a default snapshot colour, 0xf8 bits 4..7, was tried in test 79 and dropped: user, 2026-11-29; its bits are the
    # TAP Switch's since test 157)
IDS = {f'{FEATURE}.mode_switch': 0xf9, f'{FEATURE}.dsp_blocks': 0xe3, f'{FEATURE}.dsp_total': 0xe4,
       f'{FEATURE}.dsp_browser': 0xe5, f'{FEATURE}.chain_row': 0xf7, f'{FEATURE}.tap_switch': 0xf8,
       f'{FEATURE}.ear_size': 0xf5, f'{FEATURE}.stomp_view': 0xf4,
       f'{FEATURE}.cycle_dots': 0xf3, f'{FEATURE}.fs7_hold': 0xf2, f'{FEATURE}.fs8_hold': 0xf1,
       f'{FEATURE}.hold_time': 0xf0, f'{FEATURE}.cancel_time': 0xef}
PACKING = {0xf9: (116, 0, 4), 0xf7: (116, 8, 4), 0xf8: (116, 4, 4), 0xf5: (116, 16, 4), 0xf4: (116, 20, 4),
           0xf3: (115, 0, 4),        # (116 bits 16..23 and container 115 never used before)
           0xf2: (115, 4, 4), 0xf1: (115, 8, 4), 0xf0: (114, 0, 4), 0xef: (114, 4, 4),   # (test 316: container 114, never written before:
           # unset, it reads every field's default, 1.0 s and 2.5 s; 115 bits 12..19 left unused)
           0xe3: (107, 4, 4), 0xe4: (107, 8, 4), 0xe5: (107, 12, 4)}   # setting_ids.VIRTUAL's DSP fields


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
    stock_strip = pm.strip_pictures

    def strip_pictures(p, icon):            # the star a little right of its slot's middle (user, test 140): the strip
        dim, lit, w = stock_strip(p, icon)  # centres an icon from its width alone (strip_xl.s)
        return dim, lit, w - 2 * STAR_RIGHT
    pm.strip_pictures = strip_pictures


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
