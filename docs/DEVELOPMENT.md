# Development

## Layout

| Path | What |
|---|---|
| `build.py` | the whole build, from the stock `.hxf` (README.md) |
| `src/build_tap.py` | step 3: assembles `src/m4/tap_combo.s` (which includes every other `.s`) into the code cave of Entry 0, writes the hooks (branches at fixed addresses, each checked against its stock bytes first) and the generated pictures |
| `src/build_fs.py`, `src/e0.py`, `src/boxids.py`, `src/camera.py` | helpers: Entry 0 as a virtual-address image, the box code's `setImage` / `setPos` sites, the badge / box pictures |
| `src/menu_xl.py` | step 4: HXtra's Global Settings engine (`third_party/hxtra/tools/patch_menu.py`) with the XL's constants and our settings |
| `src/m4/` | the Cortex-M4 code, one file a feature (each file's header says what it does and where it hooks) |
| `src/m4/menu/` | HXtra's `strip.s` and `virtual_settings.s` with the XL's addresses |
| `src/test_*.py` | offline tests: each runs the assembled module in [unicorn](https://www.unicorn-engine.org/) with the firmware functions it calls stubbed |
| `src/make_ramrun_page.py` | a local page that runs a build from the unit's RAM (below) |
| `web/` | the build page (GitHub Pages): `index.html`, `build-worker.js`, `webcache.json` and `vendor/` (below) |
| `src/webcache.py`, `src/make_webcache.py` | what the page takes from a cache instead of clang, capstone and the font, and the script that makes it |
| `research/` | the Stomp -> XL address maps each feature was ported with, and the scripts used to find addresses |

## Tests

```sh
cd src
python test_tap_combo.py      # and test_snaps, test_long_press, test_preset_keys, test_bpm, test_dsp_meter, test_metronome
```

Each prints `ok` / `FAIL` per check and exits non-zero on a failure.

## The build page

`web/index.html` builds the firmware in the browser: `web/build-worker.js` runs `build.py` itself in
[Pyodide](https://pyodide.org) (Python in WebAssembly), its steps in the same Python instead of child processes. A browser
has no clang, no capstone and no system font, so the build takes those results from `web/webcache.json`: our assembled M4
modules, the code addresses capstone finds in the stock file, and the pictures drawn with the font (the snapshot badges,
the digits 5..8). It holds nothing from Line 6's firmware. `web/vendor/` holds the files of HXtra and hx-stomp-nam-lite
(GPL-3.0) the build reads, copied as they are.

**After any change to `src/` or `third_party/`, regenerate both before publishing**:

```sh
python src/make_webcache.py path/to/HX_Stomp_XL_v3.80.0_0x103966115.hxf
```

It builds once while recording, writes `web/webcache.json` (with the output's MD5, which the page compares its result
with) and `web/vendor/`, then builds again from the cache alone, with no clang, no capstone and no font, and fails unless
both give the same file. The page refuses a cache made from other M4 sources than `src/m4`.

To try the page locally, serve the repository's root (the page reads `../src` and `../build.py`):

```sh
python -m http.server 8000
```

then open http://localhost:8000/web/. On GitHub Pages (Settings > Pages > Deploy from a branch, `main`, `/ (root)`), the
page is at `https://<user>.github.io/<repository>/web/`; `.nojekyll` keeps Pages from dropping `__init__.py`.

The page's optional RAM run (step 3) uses HXtra's `web/ramrun.js` and RAM loader, copied to `web/vendor/hxtra/` by
`make_webcache.py` (`PAGE_ASSETS`, `WORKER_EXTRA`); after a build that matches the reference MD5, the worker runs HXtra's
`tools/hxf_ram.py plan` to make the regions it sends.

## Running a build from RAM

A build can run from the unit's RAM without being installed: nothing is written to the unit, and a power cycle brings the
installed firmware back. (Preset saves made while running from RAM do not survive a power cycle, even with the stock
firmware in RAM.)

```sh
python src/make_ramrun_page.py build/HX_Stomp_XL_v3.80.0_Stomp-DXL_v1.1.hxf path/to/HX_Stomp_XL_v3.80.0_0x103966115.hxf build/ramrun
python -m http.server 8000 --directory build/ramrun
```

Open http://localhost:8000 in Chrome or Edge (WebUSB) and follow the page; it uses HXtra's `web/ramrun.js`. On Windows
the RAM loader's USB device (1209:0001) needs the WinUSB driver (Device Manager, or Zadig).

## A setting in Extra Features

`src/menu_xl.py` lists the section's settings (`SETTINGS`, `IDS`, `PACKING`): each is a virtual setting ID of HXtra's
engine (0xcc..0xf9) stored in bits of a spare float record (105..116), saved with the stock settings. M4 code reads one
with the settings getter `GET_VALUE` (0x28e25c71): `r0 < 0` means the ID is unknown (a build without the menu), and the
code takes its default then. The value text shows about seven characters; labels are `b'Second\nFirst'`, the last line
shown on top. IDs and bits never move once a release used them (a unit keeps the value).

## Notes on the XL firmware

- Entry 0's code segment is at 0x28d92230; the module goes after the NAM build's code (0x28e5cc8c in the current build).
- Snapshots 5â€“8 are a second bank of four records swapped in and out of the stock snapshot manager (HXtra's
  `more_snapshots`); the preset file keeps the bank not playing under key 0x64 after the stock map, which the stock
  firmware skips.
- The maps in `research/` give, for each Stomp address HXtra uses, the XL's, with the evidence; `research/tools/xlmap.py`
  builds `map_all.json` by matching code between the two firmwares.
