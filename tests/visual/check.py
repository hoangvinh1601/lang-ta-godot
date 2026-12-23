#!/usr/bin/env python3
"""Looks at the pictures of the tour and says what a player would complain about. The same file in both repos.

  python3 tests/visual/check.py <shots>             check; exit 1 when something is wrong
  python3 tests/visual/check.py <shots> --approve   after LOOKING at <shots>/sheet.jpg: today's pictures become the approved ones

Always wrong, approved or not: a blank or missing picture, a hidden player, a tree or prop with a piece cut out,
things in the way filling the window, words off the window, more drawing than budget.json allows. Wrong until approved: a picture that changed.
Needs: numpy, pillow, scipy.
"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageOps
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
APPROVED = os.path.join(HERE, 'approved')
SIZE = (480, 270)          # approved pictures and the comparison
TILE = 15                  # compared in squares, so a small broken spot is not averaged away
TILE_DIFF, TILE_SHARE = 14, 0.015   # a square counts as changed over 14/255 mean difference; more than 1.5% of them = changed
SEEN = 0.8                 # at least this much of the player shows
CUT = (0.02, 0.95)         # a thing in the way is whole or gone: between these it is cut
HOW = ' (xem sheet.jpg; nếu hình mới đúng ý thì push một commit có [ảnh mới] ở nhánh riêng)'
FILL = 0.55                # things in the way never fill more of the window than this


def load(path):
    return np.asarray(Image.open(path).convert('RGB'), dtype=np.int16)


def differs(a, b, by=12):
    return np.abs(a - b).max(axis=2) > by


def blank(p):
    if p.std() < 10: return 'ảnh trống, một màu'
    if (p.max(axis=2) < 12).mean() > 0.3: return 'gần một phần ba ảnh đen kịt'
    if ((p[..., 0] > 240) & (p[..., 1] < 20) & (p[..., 2] > 240)).mean() > 0.002: return 'có mảng hồng tím: thiếu chất liệu'


def seen(shots, i):
    """How much of the player shows, counting only the pixels the player would fill with nothing in the way."""
    p = {k: load(f'{shots}/{i}.{k}.png') for k in ('all', 'noplayer', 'player', 'empty')}
    body = ndimage.binary_erosion(differs(p['player'], p['empty'], 24), iterations=1)
    return (differs(p['all'], p['noplayer'], 10) & body).sum() / max(1, body.sum()), int(body.sum())


def cuts(shots, i, things):
    """Each thing between camera and player, piece by piece: is part of it missing, compared with how it looks when left
    alone? And how much of the window do they fill together (a leaf in your face)?"""
    empty, bad = load(f'{shots}/{i}.empty.png'), []; fill = np.zeros(empty.shape[:2], bool)
    for t in things:
        whole = differs(load(f"{shots}/{i}.off{t['k']}.png"), empty)
        now = differs(load(f"{shots}/{i}.on{t['k']}.png"), empty, 6); fill |= differs(load(f"{shots}/{i}.on{t['k']}.png"), empty, 45) # a tree turned to glass is not in the way
        now = ndimage.binary_dilation(now, iterations=2)
        labels, n = ndimage.label(whole)
        for j in range(1, n + 1):
            piece = labels == j; size = piece.sum()
            if size < 600: continue
            gone = piece & ~now; share = gone.sum() / size
            if CUT[0] < share < CUT[1] and gone.sum() > 300: bad.append((t['name'], float(share)))
    return bad, float(fill.mean())


def changed(new, approved):
    """Share of small squares that look different, after a light blur that forgives edges."""
    a, b = (ndimage.uniform_filter(np.asarray(im, dtype=np.float32), (3, 3, 1)) for im in (new, approved))
    d = np.abs(a - b).mean(axis=2)
    h, w = d.shape[0] // TILE * TILE, d.shape[1] // TILE * TILE
    tiles = d[:h, :w].reshape(h // TILE, TILE, w // TILE, TILE).mean(axis=(1, 3))
    return float((tiles > TILE_DIFF).mean())


def main():
    shots, approve = sys.argv[1], '--approve' in sys.argv
    info = {'spots': {}, 'screens': {}, 'errors': []}
    for f in sorted(glob.glob(f'{shots}/info*.json')):
        for k, v in json.load(open(f)).items(): info[k].update(v) if isinstance(v, dict) else info[k].extend(v)
    tour = json.load(open(f'{HERE}/tour.json')); budget = json.load(open(f'{HERE}/budget.json'))
    names = {t['id']: t['name'] for t in tour}
    ids = [t['id'] for t in tour] + ['man-' + k for k in budget['screens']]
    for k, v in info['screens'].items():  # phone sizes: only the layout is checked
        if k not in budget['screens'] and v['ui']: budget['screens'].append(k); ids.append('man-' + k)
    os.makedirs(APPROVED, exist_ok=True)
    fails, rows = {}, []
    for i in ids:
        why, path = [], f'{shots}/{i}.png'; old_path = f'{APPROVED}/{i}.webp'
        if not os.path.exists(path): fails[i] = ['không chụp được ảnh']; continue
        full = load(path); small = ImageOps.pad(Image.open(path).convert('RGB'), SIZE, Image.LANCZOS)
        if (b := blank(full)): why.append(b)
        spot = info['spots'].get(i)
        if spot:
            share, size = seen(shots, i)
            if share < SEEN or size < 150: why.append(f'chỉ thấy {share:.0%} nhân vật')
            cut, fill = cuts(shots, i, spot['things'])
            for name, s in cut: why.append(f'"{name}" bị cắt mất {s:.0%}')
            if fill > FILL: why.append(f'đồ vật trước mặt che {fill:.0%} màn hình')
            for k in ('draws', 'tris'):
                if spot[k] > budget[k]: why.append(f'vẽ quá nặng: {k} {spot[k]:.0f}, mức cho phép {budget[k]}')
        elif i in names or i[4:] not in info['screens'] and i != 'man-ban-xuat': why.append('có ảnh nhưng thiếu số đo: lượt chụp đứt giữa chừng')
        for t in (spot or info['screens'].get(i[4:], {})).get('ui', []): why.append(f'chữ hoặc nút {t}')
        if '@' in i: rows.append((i, i, small, small, why)); fails.update({i: why}); continue
        old = Image.open(old_path).convert('RGB') if os.path.exists(old_path) else None
        if approve: why or small.save(old_path, quality=88, method=6) # a picture with a fault is never approved
        elif old is None: why.append('chưa có ảnh đã duyệt' + HOW)
        elif os.environ.get('CI') and i[4:] not in budget.get('loose', []) and (c := changed(small, old)) > TILE_SHARE: why.append(f'hình khác bản đã duyệt ở {c:.0%} khung hình{HOW}')
        if why: fails[i] = why
        rows.append((i, names.get(i, i), old or small, small, why))
    if info['errors']: fails['lỗi khi chạy'] = info['errors'][:10]
    w, h = SIZE; cols = 2; sheet = Image.new('RGB', ((w * 2 + 12) * cols, (h + 26) * -(-len(rows) // cols)), 'white'); d = ImageDraw.Draw(sheet)
    for n, (i, name, old, new, why) in enumerate(rows): # left: approved, right: now
        x, y = (n % cols) * (w * 2 + 12), n // cols * (h + 26)
        d.text((x + 4, y + 7), f"{'FAIL' if why else 'ok  '} {i}   (approved | now)", fill='#c00' if why else '#070')
        sheet.paste(old, (x, y + 24)); sheet.paste(new, (x + w + 2, y + 24))
    sheet.save(f'{shots}/sheet.jpg', quality=85)
    json.dump({'fails': fails, 'spots': info['spots']}, open(f'{shots}/report.json', 'w'), ensure_ascii=False, indent=1)
    for i, why in fails.items():
        for q in why: print(f'HỎNG  {names.get(i, i)}: {q}')
    print(f'{len(rows)} ảnh, {len(fails)} chỗ hỏng. Xem {shots}/sheet.jpg')
    sys.exit(1 if fails else 0)


if __name__ == '__main__': main()
