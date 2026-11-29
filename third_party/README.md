# third_party

The build uses two GPL-3.0 projects. To build on your computer, clone them here, so that this folder holds `hxtra/` and
`hx-stomp-nam-lite/`. (The build page runs a copy of only the files the build reads, in
[web/vendor/](../web/vendor/README.md).)

```sh
git clone https://github.com/wisemandenny/hxtra third_party/hxtra
git clone https://github.com/nocaseguy/hx-stomp-nam-lite third_party/hx-stomp-nam-lite
```

Stomp DXL was built and checked with both projects as of their CHANGELOG entry of **2026-11-06**. Both projects have
no version numbers; if a later version changes a tool this build calls, check out a commit from that date:

```sh
git -C third_party/hxtra checkout "$(git -C third_party/hxtra rev-list -1 --before=2026-11-07 HEAD)"
git -C third_party/hx-stomp-nam-lite checkout "$(git -C third_party/hx-stomp-nam-lite rev-list -1 --before=2026-11-07 HEAD)"
```

They can live elsewhere: set `HXTRA` and `NAM_LITE` to their folders.
