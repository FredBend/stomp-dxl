// Stomp DXL's build, in the browser: build.py itself, run by Pyodide (Python compiled to WebAssembly).
//
// The page sends the stock firmware the user picked; nothing leaves the computer. build.py runs as on a desktop, its
// steps (and nam-lite's) in this same Python instead of child processes. What a browser lacks (clang for the M4 code,
// capstone, the font) comes from webcache.json, made by src/make_webcache.py, which also lists every file the build
// reads: ours from the repository (../src, ../build.py), the GPL-3.0 tools of HXtra and hx-stomp-nam-lite from vendor/.
// The result's MD5 is checked against the reference build's, pinned in webcache.json.
//
// Modelled on the web/firmware-worker.js of HXtra (wisemandenny) and hx-stomp-nam-lite (nocaseguy), GPL-3.0: Pyodide from
// jsDelivr, the repository's Python scripts run in place, and the M4 code taken from a cache made at release time.
//
// in:  {type: "build", stock: ArrayBuffer}
// out: {type: "progress", step, of, text} | {type: "log", text} | {type: "error", text}
//      | {type: "done", file, bytes, md5, pinned, version, ram: {regions, checks} | {error}}

var PYODIDE = "https://cdn.jsdelivr.net/pyodide/v0.26.4/full/";
var HERE = new URL("./", self.location.href).href;         // web/
var ROOT = new URL("../", self.location.href).href;        // the repository

// build.py's child processes, run in this Python: each script as __main__ with its argv, cwd and environment, its
// folder first on sys.path, and the modules it imported forgotten afterwards (HXtra and nam-lite both have a
// patch_amp.py, l6ia.py...: each step must import its own).
var DRIVER = [
  "import contextlib, io, os, runpy, subprocess, sys",
  "def _child(args, cwd=None, env=None, capture_output=False, text=False, **kw):",
  "    args = [str(a) for a in args]",
  "    script = os.path.abspath(os.path.join(cwd or os.getcwd(), args[1]))",
  "    _step(os.path.basename(script))",
  "    saved = dict(sys.modules), list(sys.path), dict(os.environ), os.getcwd(), list(sys.argv)",
  "    out, code = io.StringIO(), 0",
  "    try:",
  "        if cwd:",
  "            os.chdir(cwd)",
  "        if env is not None:",
  "            os.environ.clear(); os.environ.update(env)",
  "        sys.argv = args[1:]",
  "        sys.path.insert(0, os.path.dirname(script))",
  "        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):",
  "            try:",
  "                runpy.run_path(script, run_name='__main__')",
  "            except SystemExit as e:",
  "                if isinstance(e.code, int):",
  "                    code = e.code",
  "                elif e.code is not None:",
  "                    print(e.code)",
  "                    code = 1",
  "    finally:",
  "        modules, path, environ, cwd0, argv = saved",
  "        for k in [k for k in sys.modules if k not in modules]:",
  "            del sys.modules[k]",
  "        sys.path[:] = path",
  "        os.environ.clear(); os.environ.update(environ)",
  "        os.chdir(cwd0)",
  "        sys.argv = argv",
  "    log = out.getvalue()",
  "    if not capture_output:",
  "        _log(log)",
  "    return subprocess.CompletedProcess(args, code, log if capture_output else None, '' if capture_output else None)",
  "subprocess.run = _child",
].join("\n");

var py = null, cache = null;

function post(msg, transfer) { self.postMessage(msg, transfer || []); }

// the steps, as build.py and nam-lite's build.py run them
var STEPS = {
  "build.py": null,
  "nam_multi.py": [2, "Building NAM A2 Lite's DSP kernel"],
  "patch_amp.py": [3, "Adding NAM A2 Lite"],
  "l6ia_verify.py": [3, "Adding NAM A2 Lite"],
  "hxf.py": [3, "Adding NAM A2 Lite"],
  "patch_click.py": [4, "Adding the Metronome's click"],
  "build_tap.py": [5, "Adding the footswitches, the screen and the snapshots"],
  "menu_xl.py": [6, "Adding the Extra Features settings"],
  "hxf_ram.py": [7, "Preparing the optional RAM run"],
};
var OF = 7;
function progress(step, text) { post({ type: "progress", step: step, of: OF, text: text }); }

function mkdirs(p, path) {
  var parts = path.split("/").slice(0, -1), d = "";
  parts.forEach(function (s) {
    if (!s) return;
    d += "/" + s;
    try { p.FS.mkdir(d); } catch (e) { /* exists */ }
  });
}

async function fetchBytes(url) {
  var r = await fetch(url, { cache: "no-cache" });
  if (!r.ok) throw new Error("Could not load " + url + " (" + r.status + ").");
  return new Uint8Array(await r.arrayBuffer());
}

async function boot() {
  if (py) return py;
  progress(1, "Loading Python and the build tools (about 30 MB, once)");
  importScripts(PYODIDE + "pyodide.js");
  var p = await loadPyodide({ indexURL: PYODIDE });
  await p.loadPackage(["numpy", "pillow"]);
  cache = JSON.parse(new TextDecoder().decode(await fetchBytes(HERE + "webcache.json")));
  var files = [["build.py", ROOT + "build.py"]]
    .concat(cache.files.src.map(function (f) { return [f, ROOT + f]; }))
    .concat(cache.files.vendor.map(function (f) { return ["third_party/" + f, HERE + "vendor/" + f]; }));
  var got = await Promise.all(files.map(async function (f) { return [f[0], await fetchBytes(f[1])]; }));
  got.forEach(function (f) { mkdirs(p, "/repo/" + f[0]); p.FS.writeFile("/repo/" + f[0], f[1]); });
  mkdirs(p, "/repo/web/webcache.json");
  p.FS.writeFile("/repo/web/webcache.json", JSON.stringify(cache));
  p.globals.set("_log", function (text) { if (text) post({ type: "log", text: String(text) }); });
  p.globals.set("_step", function (name) {
    var s = STEPS[name];
    if (s) progress(s[0], s[1] + "…");
  });
  p.runPython(DRIVER);
  py = p;
  return p;
}

async function build(stock) {
  var p = await boot();
  progress(2, "Checking your firmware file…");
  mkdirs(p, "/repo/stock/x");
  p.FS.writeFile("/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf", new Uint8Array(stock));
  stock = null;
  var md5 = p.runPython("import hashlib; hashlib.md5(open('/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf','rb').read()).hexdigest()");
  if (md5 !== cache.stock_md5) {
    p.FS.unlink("/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf");
    throw new Error("This is not the stock HX Stomp XL 3.80.0 firmware, HX_Stomp_XL_v3.80.0_0x103966115.hxf (its MD5 is " +
                    md5 + ", the stock file's is " + cache.stock_md5 + "). Stomp DXL is for the HX Stomp XL only.");
  }
  post({ type: "log", text: "stock firmware: HX Stomp XL 3.80.0 (MD5 " + md5 + ")\n" });
  var file = "HX_Stomp_XL_v3.80.0_Stomp-DXL_v" + cache.version + ".hxf";
  var out = "/repo/build/" + file;
  p.globals.set("_argv", p.toPy(["/repo/build.py", "/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf", "-o", out, "--no-check"]));
  var code = p.runPython([
    "os.chdir('/repo')",
    "os.environ['STOMP_DXL_WEBCACHE'] = '/repo/web/webcache.json'",
    "os.environ['PYTHONUTF8'] = '1'",
    "subprocess.run([sys.executable or 'python'] + list(_argv), cwd='/repo').returncode",
  ].join("\n"));
  if (code !== 0) {
    try { p.FS.unlink("/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf"); } catch (e) { /* gone */ }
    throw new Error("The build failed (see the log).");
  }
  progress(7, "Checking the result…");
  var outMd5 = p.runPython("import hashlib; hashlib.md5(open('" + out + "','rb').read()).hexdigest()");
  var ram = outMd5 === cache.md5 ? ramPlan(p, out) : { error: "not the reference build" };
  try { p.FS.unlink("/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf"); } catch (e) { /* gone */ }
  var bytes = p.FS.readFile(out);
  p.FS.unlink(out);
  var buf = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
  post({ type: "done", file: file, bytes: buf, md5: outMd5, pinned: outMd5 === cache.md5, version: cache.version, ram: ram },
       [buf].concat(ram.regions ? ram.regions.map(function (r) { return r.bytes; }) : []));
}

// The RAM run of the built file (the page's "try it first"), as HXtra's page makes it: what HXtra's tools/hxf_ram.py
// plan gives, the regions to send to the unit's RAM and the checks. A failure leaves the build as it is, without a RAM run.
function ramPlan(p, out) {
  var dir = "/repo/build/ram";
  try {
    p.globals.set("_ram_argv", p.toPy(["/repo/third_party/hxtra/tools/hxf_ram.py", "plan", out,
                                       "--stock", "/repo/stock/HX_Stomp_XL_v3.80.0_0x103966115.hxf", "--out", dir]));
    var code = p.runPython("subprocess.run([sys.executable or 'python'] + list(_ram_argv), cwd='/repo').returncode");
    if (code !== 0) throw new Error("hxf_ram.py plan failed (exit " + code + ")");
    var meta = JSON.parse(new TextDecoder().decode(p.FS.readFile(dir + "/plan.json")));
    var regions = meta.regions.map(function (r) {
      var b = p.FS.readFile(dir + "/" + r.file);
      return { addr: r.addr, label: r.label, bytes: b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) };
    });
    return { regions: regions, checks: meta.checks };
  } catch (e) {
    post({ type: "log", text: "RAM run not available: " + (e && e.message ? e.message : e) + "\n" });
    return { error: String(e && e.message ? e.message : e) };
  } finally {
    try {
      p.FS.readdir(dir).forEach(function (f) { if (f !== "." && f !== "..") p.FS.unlink(dir + "/" + f); });
      p.FS.rmdir(dir);
    } catch (e) { /* not made */ }
  }
}

self.onmessage = function (e) {
  if (e.data && e.data.type === "build") {
    build(e.data.stock).catch(function (err) {
      post({ type: "error", text: String(err && err.message || err) });
    });
  }
};
