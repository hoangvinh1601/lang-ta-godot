"""Puts web/guard.js and web/keys.js (copies of lang-ta-web/src/) and web/glue.js into the page head of the browser build,
and a line that loads web/camera.js (written by lang-ta-web/tools/export-world.mjs), which tools/gate.sh export puts beside the page.
Run after changing any of them: python3 tools/page_head.py"""
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def small(f): # without the comment lines
    return "\n".join(l for l in (root / "web" / f).read_text().splitlines() if not l.strip().startswith("//"))
head = "<style>html,body{background:#8fd8ff}" \
    "@media(orientation:portrait) and (pointer:coarse){body::after{content:'Xoay ngang điện thoại để chơi nhé';position:fixed;inset:0;display:grid;place-items:center;background:#8fd8ff;color:#3b2a1e;font:700 22px sans-serif;z-index:9}}</style>" + "".join("<script>%s</script>" % small(f) for f in ["guard.js", "keys.js", "glue.js"]) + "<script src='camera.js'></script>"
cfg = root / "export_presets.cfg"
text = cfg.read_text()
line = 'html/head_include="%s"\n' % head.replace("\\", "\\\\").replace('"', '\\"')
text, n = re.subn(r'html/head_include=".*?(?<!\\)"\n', lambda m: line, text, flags=re.S)
assert n == 1
cfg.write_text(text)
