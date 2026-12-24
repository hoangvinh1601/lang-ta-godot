#!/usr/bin/env python3
"""Looks at the pictures of the tour and says what a player would complain about. The same file in both repos.

  python3 tests/visual/check.py <shots>             check; exit 1 when something is wrong
  python3 tests/visual/check.py <shots> --approve   after LOOKING at <shots>/sheet.jpg: today's pictures become the approved ones

Always wrong, approved or not: a blank or missing picture, a hidden player, words off the window, more drawing than budget.json allows. Wrong until approved: a picture that changed.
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
HOW = ' (xem sheet.jpg; nếu hình mới đúng ý thì push một commit có [ảnh mới] ở nhánh riêng)'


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
    return (differs(p['all'], p['noplayer'], 4) & body).sum() / max(1, body.sum()), int(body.sum())


def changed(new, approved):
    """Share of small squares that look different, after a light blur that forgives edges."""
    a, b = (ndimage.uniform_filter(np.asarray(im, dtype=np.float32), (3, 3, 1)) for im in (new, approved))
    d = np.abs(a - b).mean(axis=2)
    h, w = d.shape[0] // TILE * TILE, d.shape[1] // TILE * TILE
    tiles = d[:h, :w].reshape(h // TILE, TILE, w // TILE, TILE).mean(axis=(1, 3))
    return float((tiles > TILE_DIFF).mean())


def heavy(row, budget):
    return [f'vẽ quá nặng: {k} {row[k]:.0f}, mức cho phép {budget[k]}' for k in ('draws', 'tris') if row.get(k, 0) > budget[k]]


def main():
    shots, approve = sys.argv[1], '--approve' in sys.argv
    info = {'spots': {}, 'screens': {}, 'errors': []}
    for f in sorted(glob.glob(f'{shots}/info*.json')):
        for k, v in json.load(open(f)).items(): info[k].update(v) if isinstance(v, dict) else info[k].extend(v)
    tour = json.load(open(f'{HERE}/tour.json')); budget = json.load(open(f'{HERE}/budget.json'))
    names = {t['id']: t['name'] for t in tour}; most = {t['id']: t['seen'] for t in tour if 'seen' in t}  # in the water less of you shows
    ids = [t['id'] for t in tour] + ['man-' + k for k in budget['screens']]
    for k, v in info['screens'].items():  # phone sizes: only the layout and the weight are checked
        if k not in budget['screens'] and (v['ui'] or heavy(v, budget)): budget['screens'].append(k); ids.append('man-' + k)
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
            if share < most.get(i, SEEN) or size < 150: why.append(f'chỉ thấy {share:.0%} nhân vật')
        elif i in names or i[4:] not in info['screens'] and i != 'man-ban-xuat': why.append('có ảnh nhưng thiếu số đo: lượt chụp đứt giữa chừng')
        row = spot or info['screens'].get(i[4:], {}); why += heavy(row, budget) + [f'chữ hoặc nút {t}' for t in row.get('ui', [])]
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
