# Poly Haven photos -> soft painted look that sits with the cartoon villagers (one style, not photo + toy):
# blur the fine noise, keep the big shapes, pull every pixel halfway to the texture's mean colour, warm it a touch.
# python3 tools/stylize.py <source dir with Poly Haven *_diff_1k.jpg> assets/textures/ph
import sys
from PIL import Image, ImageFilter, ImageOps, ImageEnhance, ImageStat
src, out = sys.argv[1], sys.argv[2]
SPEC = {  # name: size, detail kept (0..1), grey detail map (tinted in game)?
    'leafy_grass': (512, 0.35, True), 'brown_mud_dry': (512, 0.45, False), 'clay_roof_tiles_02': (512, 0.7, False),
    'thatch_roof_angled': (512, 0.55, True), 'clay_plaster': (256, 0.4, True), 'wood_planks': (256, 0.6, False), 'red_brick_03': (256, 0.6, False),
}
for name, (size, keep, grey) in SPEC.items():
    im = Image.open(f'{src}/{name}.jpg').convert('RGB').resize((size, size), Image.LANCZOS)
    im = im.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(0.8))
    if grey:
        im = ImageOps.autocontrast(ImageOps.grayscale(im), cutoff=2).convert('RGB')
    flat = Image.new('RGB', im.size, tuple(int(v) for v in ImageStat.Stat(im).mean))
    im = Image.blend(flat, im, keep)
    if grey:  # light detail map, tinted in game
        im = ImageEnhance.Brightness(im).enhance(1.0 + (0.9 - ImageStat.Stat(im).mean[0] / 255))
    else:
        im = ImageEnhance.Color(im).enhance(1.15)
        r, g, b = im.split(); im = Image.merge('RGB', (r.point(lambda v: min(255, int(v * 1.05))), g, b.point(lambda v: int(v * 0.95))))
    im.save(f'{out}/{name}.jpg', quality=88)
    print(name, im.size)
