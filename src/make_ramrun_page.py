"""Make a local page that runs one built .hxf from the HX Stomp XL's RAM over WebUSB (HXtra's web/ramrun.js, the same
three steps as its setup page), nothing written to the unit.

usage: make_ramrun_page.py BUILT.hxf STOCK.hxf OUTDIR
then:  python -m http.server 8000 --directory OUTDIR   and open http://localhost:8000 in Chrome or Edge
"""
import os, sys, shutil, subprocess, hashlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from e0 import HX  # noqa: E402  (third_party/hxtra or upstream/hxtra)

PAGE = r'''<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>XL RAM Run</title>
<style>
:root{--bg:#fafafa;--fg:#1d1d1f;--mut:#666;--acc:#0a66c2;--ok:#1a7f37;--bad:#c62828;--box:#fff;--line:#ddd}
@media (prefers-color-scheme:dark){:root{--bg:#161618;--fg:#eee;--mut:#aaa;--acc:#5aa2ff;--ok:#4cc36a;--bad:#ff6b6b;--box:#222226;--line:#333}}
body{background:var(--bg);color:var(--fg);font:16px/1.5 system-ui,sans-serif;margin:0;padding:16px}
main{max-width:720px;margin:auto}
.box{background:var(--box);border:1px solid var(--line);border-radius:10px;padding:16px;margin:16px 0}
button{font:inherit;padding:10px 18px;border-radius:8px;border:0;background:var(--acc);color:#fff;cursor:pointer}
button:disabled{opacity:.5;cursor:default}
#bar{height:8px;background:var(--acc);width:0;border-radius:4px;transition:width .2s}
#barw{background:var(--line);border-radius:4px;margin:12px 0}
pre{white-space:pre-wrap;font-size:13px;max-height:280px;overflow:auto;color:var(--mut)}
.ok{color:var(--ok)}.bad{color:var(--bad)} code{font-size:14px}
</style></head><body><main>
<h1>Lancer le test en RAM (HX Stomp XL)</h1>
<div class="box">
<p>Firmware : <code>__NAME__</code><br>MD5 <code>__MD5__</code></p>
<p>Rien n'est écrit dans le pédalier : il tourne depuis sa mémoire vive. Un arrêt / rallumage remet le firmware installé.</p>
<ol><li>Fermez HX Edit et Line 6 Updater.</li><li>Le XL doit avoir le firmware 3.80.0 d'origine installé.</li>
<li>Cliquez sur Lancer ; le navigateur demandera trois fois de choisir un appareil (le XL, puis « LPC » / appareil inconnu, puis le chargeur RAM). Cliquez sur Continuer quand la page le demande.</li></ol>
<button id="go" disabled>Lancer</button> <button id="next" hidden>Continuer</button>
<div id="barw"><div id="bar"></div></div>
<p id="status">Chargement…</p>
<pre id="log"></pre>
</div></main>
<script src="ramrun.js"></script>
<script>
"use strict";
var $=function(i){return document.getElementById(i)}, plan=null, loader=null;
var STAGES={line6:"Passage du XL en mode mise à jour…",dfu:"Envoi du chargeur RAM…",loader:"Connexion au chargeur RAM…",upload:"Envoi du firmware…",check:"Vérification…",go:"Démarrage…"};
function log(t){$("log").textContent+=t;$("log").scrollTop=1e9}
if(!(navigator.usb&&navigator.usb.requestDevice)){$("status").textContent="Ce navigateur n'a pas WebUSB : ouvrez la page dans Chrome ou Edge.";}
else Promise.all([fetch("plan/plan.json").then(function(r){return r.json()}),fetch("firmware-ramboot.dfu").then(function(r){return r.arrayBuffer()})])
.then(function(a){plan=a[0];loader=new Uint8Array(a[1]);
 return Promise.all(plan.regions.map(function(r){return fetch("plan/"+r.file).then(function(x){return x.arrayBuffer()}).then(function(b){r.bytes=new Uint8Array(b)})}))})
.then(function(){$("go").disabled=false;$("status").textContent="Prêt.";},function(e){$("status").textContent="Erreur de chargement : "+e;});
$("go").onclick=function(){
 $("go").disabled=true;$("log").textContent="";$("status").className="";
 RAMRUN.run({usb:navigator.usb,plan:plan,loader:loader,log:log,
  stage:function(s){$("bar").style.width="0%";$("status").textContent=STAGES[s]||s},
  progress:function(f){$("bar").style.width=Math.round(100*f)+"%"},
  ask:function(s){$("status").textContent="Cliquez sur Continuer, puis choisissez l'appareil ("+(s==="dfu"?"LPC / appareil inconnu":"chargeur RAM 1209:0001")+").";$("next").hidden=false;
   return new Promise(function(res){$("next").onclick=function(){$("next").hidden=true;res()}})},
  unask:function(){$("next").hidden=true}
 }).then(function(){$("status").className="ok";$("status").textContent="Le firmware de test tourne sur le XL.";},
  function(e){$("next").hidden=true;$("go").disabled=false;$("status").className="bad";$("status").textContent="Échec ("+(e&&e.code||"?")+") : "+(e&&e.message||e);log("\n"+(e&&e.message||e)+"\n")});
};
</script></body></html>
'''


def main(built, stock, out):
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)
    subprocess.check_call([sys.executable, os.path.join(HX, 'tools', 'hxf_ram.py'), 'plan', built, '--stock', stock,
                           '--out', os.path.join(out, 'plan')])
    shutil.copy(os.path.join(HX, 'web', 'ramrun.js'), out)
    shutil.copy(os.path.join(HX, 'tools', 'ramboot', 'firmware-ramboot.dfu'), out)
    md5 = hashlib.md5(open(built, 'rb').read()).hexdigest()
    page = PAGE.replace('__NAME__', os.path.basename(built)).replace('__MD5__', md5)
    open(os.path.join(out, 'index.html'), 'w', encoding='utf-8').write(page)
    print(f'[+] {out}: python -m http.server 8000 --directory "{out}"  then http://localhost:8000 in Chrome/Edge')


if __name__ == '__main__':
    main(*sys.argv[1:4])
