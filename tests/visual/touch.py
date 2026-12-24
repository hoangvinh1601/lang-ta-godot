"""Joins the close pictures of touch.gd into sheets to look at: python3 touch.py <pictures> <out prefix> [columns]"""
import glob, os, sys
from PIL import Image, ImageDraw
src, out, cols = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 5
W = 1600 // cols; H = W * 5 // 8 + 14; files = sorted(glob.glob(src + '/*.png')); per = cols * 8
for k in range(0, len(files), per):
    part = files[k:k + per]; sheet = Image.new('RGB', (W * cols, H * -(-len(part) // cols)))
    for i, f in enumerate(part):
        im = Image.open(f).convert('RGB'); im.thumbnail((W, H - 14)); at = (i % cols * W, i // cols * H); sheet.paste(im, (at[0], at[1] + 14)); ImageDraw.Draw(sheet).text((at[0] + 3, at[1] + 1), os.path.basename(f)[:-4], fill='white')
    sheet.save(f'{out}{k // per}.jpg', quality=86); print(f'{out}{k // per}.jpg', len(part))
