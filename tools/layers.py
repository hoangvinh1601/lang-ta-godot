#!/usr/bin/env python3
"""Rules know nothing of the screen, the picture knows nothing of the buttons: each layer may only load the ones before it."""
import glob, os, re, sys
ORDER = {'core': 1, 'games': 1, 'game': 2, 'net': 3, 'village': 4, 'render': 4, 'ui': 5}
# What you own changes in the rules, never on a screen; and one file reads and writes what is saved.
OWN = re.compile(r'''\b(?:life|l)\.(?:xu|bag|plots|friends|picked|home|route|daily)\b[\w.\[\]"']*\s*[-+*/]?=(?!=)|\blife\.\w+\.erase''')
# Known debts from before this rule; the list may only get shorter.
DEBTS = set(filter(None, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'layers_debts.txt')).read().split('\n')))
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); found = set()
for f in sorted(glob.glob('scripts/*/*.gd')):
    layer = f.split('/')[1]
    for to in re.findall(r'res://scripts/([a-z_]+/[a-z_]+\.gd)', open(f, encoding='utf-8').read()):
        if ORDER[to.split('/')[0]] > ORDER[layer]: found.add(f'{f[8:]} > {to}')
    code = open(f, encoding='utf-8').read(); own = [m for m in OWN.findall(code)] if ORDER[layer] > 3 else []
    if own: found.add(f'{f[8:]} đổi xu, túi, nhà: {own}')
    if 'user://' in code and f != 'scripts/game/store.gd': found.add(f'{f[8:]} tự mở file lưu')
if '--write' in sys.argv: open('tools/layers_debts.txt', 'w').write('\n'.join(sorted(found)) + '\n')
new, paid = found - DEBTS, DEBTS - found
for x in sorted(new): print('HỎNG  gọi ngược tầng:', x)
for x in sorted(paid): print('HỎNG  đã trả nợ, xoá khỏi tools/layers_debts.txt:', x)
sys.exit(1 if (new or paid) and '--write' not in sys.argv else 0)
