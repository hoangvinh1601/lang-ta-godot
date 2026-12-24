"""Joins the round 3 pictures into sheets 1600 wide, each picture with its name, and lists them: python3 round3.py <pictures by job> <out dir> <web|godot>"""
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont
src, out, build = sys.argv[1:4]; os.makedirs(out, exist_ok=True); font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13); lines = []
KIND = [("map", "ban-do", 4, 6), ("games", "tro-choi", 3, 5), ("chains", "chuoi", 3, 5), ("phones", "tro-dien-thoai", 0, 0), ("screens", "man-hinh", 0, 0), ("asks", "xin-them", 0, 0), ("more", "tro-choi-them", 0, 0)]
def sheet(files, name, cols, rows, ratio):
    w = 1600 // cols; h = round(w * ratio) + 20
    for k in range(0, len(files), cols * rows):
        part = files[k:k + cols * rows]; s = Image.new("RGB", (w * cols, h * -(-len(part) // cols))); d = ImageDraw.Draw(s)
        for i, f in enumerate(part):
            im = Image.open(f).convert("RGB"); im.thumbnail((w - 4, h - 20)); x, y = i % cols * w, i // cols * h; s.paste(im, (x, y + 20)); d.text((x + 3, y + 2), os.path.basename(f)[:-4], fill="white", font=font)
        to = f"{name}-{k // (cols * rows) + 1:02d}.jpg"; s.save(f"{out}/{to}", quality=84); lines.append(f"\n## {to}\n" + "\n".join("- " + os.path.basename(f)[:-4] for f in part))
for kind, name, cols, rows in KIND:
    files = sorted(glob.glob(f"{src}/anh-{kind}-*/*.png"), key=os.path.basename)
    if cols: sheet(files, name, cols, rows, 9 / 16); continue
    shape = lambda f: (lambda s: "doc" if s[1] > s[0] else "ngang" if s[1] < 500 else "may-tinh")(Image.open(f).size)
    for size, c, r, ratio in [("may-tinh", 3, 5, 9 / 16), ("doc", 6, 3, 844 / 390), ("ngang", 3, 6, 390 / 844)]: sheet([f for f in files if shape(f) == size], f"{name}-{size}", c, r, ratio)
open(f"{out}/danh-sach.md", "w").write(f"# Ảnh chung vòng 3, bản {build}: tấm nào có chỗ nào\nBản đồ: luoi = điểm trên lưới 12 m; x, z là vị trí (m trước số là âm), h là hướng nhìn theo độ.\n" + "\n".join(lines) + "\n"); print(len(lines), "tấm")
