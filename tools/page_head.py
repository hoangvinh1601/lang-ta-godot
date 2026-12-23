"""Puts web/guard.js (a copy of lang-ta-web/src/guard.js) and web/glue.js into the page head of the browser build.
Run after changing either file: python3 tools/page_head.py"""
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
def small(f): # without the comment lines
    return "\n".join(l for l in (root / "web" / f).read_text().splitlines() if not l.strip().startswith("//"))
head = "<style>html,body{background:#8fd8ff}</style><script>%s</script><script>%s</script>" % (small("guard.js"), small("glue.js"))
cfg = root / "export_presets.cfg"
text = cfg.read_text()
line = 'html/head_include="%s"\n' % head.replace("\\", "\\\\").replace('"', '\\"')
text, n = re.subn(r'html/head_include=".*?(?<!\\)"\n', lambda m: line, text, flags=re.S)
assert n == 1
cfg.write_text(text)
