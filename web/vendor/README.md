# web/vendor

The files of the two GPL-3.0 projects Stomp DXL builds on that the build page runs, copied unchanged from
`third_party/` by `src/make_webcache.py` (do not edit them here: regenerate):

- `hxtra/`: [HXtra](https://github.com/wisemandenny/hxtra) by wisemandenny, GPL-3.0 (`hxtra/LICENSE`)
- `hx-stomp-nam-lite/`: [hx-stomp-nam-lite](https://github.com/nocaseguy/hx-stomp-nam-lite) by nocaseguy, GPL-3.0
  (`hx-stomp-nam-lite/LICENSE`)

Only the files the build reads are here, plus what the page runs itself: nam-lite's capture converter
`web/nam2ir-core.js` (step 4), and HXtra's RAM run (`web/ramrun.js`, `tools/hxf_ram.py`, and its RAM loader
`tools/ramboot/firmware-ramboot.dfu` and `ramboot-hook.bin`, HXtra's own small programs, built from its `src/ramboot`).
As of the versions given in [third_party/README.md](../../third_party/README.md).
