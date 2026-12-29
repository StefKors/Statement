#!/usr/bin/env python3
"""Draw photo.jpg, the sample picture in the screenshots, and give it invented camera details.

The picture is made here from scratch, so it belongs to this project and shows no real place.
Usage: python3 Scripts/screenshots/make_photo.py
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

W, H = 2400, 1600
SHORE = 1130
random.seed(7)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def vertical(stops, height):
    """A gradient through (position, colour) stops."""
    column = Image.new("RGB", (1, height))
    for y in range(height):
        t = y / (height - 1)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                column.putpixel((0, y), mix(c0, c1, (t - t0) / (t1 - t0)))
                break
    return column.resize((W, height))


def noise_line(base, height, rough, step=4):
    """A mountain ridge: midpoint displacement, from left to right."""
    points = [random.uniform(-1, 1), random.uniform(-1, 1)]
    spread = 1.0
    while len(points) < W // step + 2:
        points = [value for a, b in zip(points, points[1:]) for value in (a, (a + b) / 2 + random.uniform(-spread, spread))] + [points[-1]]
        spread *= rough
    low, high = min(points), max(points)
    return [(i * step, base - (p - low) / (high - low) * height) for i, p in enumerate(points[:W // step + 2])]


def clouds(scale, contrast):
    layer = Image.new("L", (W, H), 128)
    for size, weight in ((scale, 0.5), (scale // 2, 0.35), (scale // 4, 0.25), (scale // 9, 0.18)):
        grid = Image.effect_noise((max(2, W // size), max(2, H * 3 // size)), 90).resize((W, H), Image.BICUBIC)
        layer = Image.blend(layer, grid, weight)
    return layer.point(lambda v: max(0, min(255, int((v - 128) * contrast + 40))))


def pine(draw, x, foot, height, color):
    top = foot - height
    for level in range(14):
        t = level / 13
        y = top + height * (0.04 + 0.9 * t)
        half = height * (0.02 + 0.17 * t) * random.uniform(0.75, 1.15)
        draw.polygon([(x, y - height * 0.11), (x - half, y + height * 0.05), (x + half * random.uniform(0.85, 1.1), y + height * 0.05)], fill=color)
    draw.rectangle([x - height * 0.012, foot - height * 0.08, x + height * 0.012, foot], fill=color)


def bank_top(px):
    return H - 310 * max(0, 1 - px / 1650) ** 1.25


image = vertical([(0, (52, 92, 150)), (0.35, (126, 160, 196)), (0.56, (244, 196, 150)), (0.70, (255, 226, 178)), (1, (255, 230, 190))], H)
sun = (1560, 760)
glow = Image.new("L", (W // 8, H // 8), 0)
for radius, light in ((190, 40), (130, 70), (80, 120), (40, 190), (12, 255)):
    ImageDraw.Draw(glow).ellipse([sun[0] / 8 - radius, sun[1] / 8 - radius, sun[0] / 8 + radius, sun[1] / 8 + radius], fill=light)
glow = glow.filter(ImageFilter.GaussianBlur(14)).resize((W, H), Image.BICUBIC)
sky_clouds = clouds(700, 1.5).filter(ImageFilter.GaussianBlur(5))
sky_clouds = ImageChops.multiply(sky_clouds, vertical([(0, (190,) * 3), (0.5, (230,) * 3), (0.62, (60,) * 3), (1, (0,) * 3)], H).convert("L"))
image = Image.composite(Image.new("RGB", (W, H), (255, 224, 204)), image, sky_clouds)
image = Image.composite(Image.new("RGB", (W, H), (255, 236, 190)), image, glow)

# Ridges from far to near: each one darker, and paler at its foot where the mist hangs.
for base, height, rough, top, foot in (
    (960, 430, 0.50, (122, 142, 178), (226, 200, 188)),
    (1010, 340, 0.52, (92, 112, 148), (206, 184, 178)),
    (1070, 240, 0.54, (62, 88, 112), (168, 160, 156)),
    (1120, 150, 0.56, (44, 74, 78), (104, 122, 104)),
):
    ridge = noise_line(base, height, rough)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(0, H), *ridge, (W, H)], fill=255)
    layer = Image.new("RGB", (W, H), foot)
    peak = int(base - height)
    layer.paste(vertical([(0, top), (0.35, mix(top, foot, 0.25)), (1, foot)], SHORE - peak + 40), (0, peak))
    rock = clouds(150, 1.1).filter(ImageFilter.GaussianBlur(3))
    layer = Image.composite(ImageEnhance.Brightness(layer).enhance(1.13), layer, rock)
    image.paste(layer, (0, 0), mask.filter(ImageFilter.GaussianBlur(1)))

draw = ImageDraw.Draw(image)
x = -20
while x < W + 20:
    edge = abs(x - W * 0.6) / W
    height = random.uniform(50, 90) + 190 * max(0, edge - 0.12) ** 1.2 * random.uniform(0.7, 1.4) * 2
    pine(draw, x, SHORE + 4, height, mix((22, 46, 42), (52, 78, 62), random.random() * 0.7))
    x += random.uniform(12, 34)

# The lake mirrors everything above it, a little darker and drawn out by the ripples.
mirror = image.crop((0, SHORE - (H - SHORE), W, SHORE)).transpose(Image.FLIP_TOP_BOTTOM)
mirror = ImageEnhance.Brightness(mirror.filter(ImageFilter.GaussianBlur(2))).enhance(0.84)
water = Image.new("RGB", mirror.size)
for y in range(mirror.height):
    reach = 1 + y / 26
    shift = round(math.sin(y * 0.55) * reach + math.sin(y * 0.17 + 2) * reach * 1.4)
    row = mirror.crop((0, y, W, y + 1))
    water.paste(ImageChops.offset(row, shift, 0), (0, y))
water = Image.blend(water, vertical([(0, (150, 160, 160)), (1, (24, 58, 84))], mirror.height), 0.28)
image.paste(water, (0, SHORE))
ImageDraw.Draw(image).line([(0, SHORE), (W, SHORE)], fill=(196, 188, 164), width=3)

# A meadow in the near corner, with grass and flowers in strong colours for the filters to work on.
bank = [(px, bank_top(px) + 6 * math.sin(px / 70)) for px in range(0, 1660, 10)]
draw = ImageDraw.Draw(image)
draw.polygon([(0, H), *bank, (1660, H)], fill=(44, 74, 34))
for _ in range(26000):
    px = random.triangular(0, 1640, 0)
    top = bank_top(px)
    py = random.uniform(top - 6, H + 20)
    depth = (py - top) / max(70, H - top)
    length = random.uniform(14, 30) * (1 + depth * 1.3)
    draw.line([(px, py), (px + random.uniform(-9, 9), py - length)], fill=mix((92, 128, 48), (30, 60, 28), random.random()), width=2)
for _ in range(330):
    px = random.triangular(0, 1450, 0)
    top = bank_top(px)
    py = random.uniform(top, H)
    r = random.uniform(3, 6) * (1 + (py - top) / 170)
    color = random.choice([(214, 58, 62), (232, 90, 60), (246, 196, 62), (238, 236, 226), (150, 92, 178)])
    draw.ellipse([px - r, py - r * 0.8, px + r, py + r * 0.8], fill=color)
    draw.ellipse([px - r * 0.3, py - r * 0.3, px + r * 0.3, py + r * 0.3], fill=mix(color, (60, 40, 20), 0.5))

# No film grain: it would make every screenshot several times larger.
image = image.filter(ImageFilter.GaussianBlur(1.4))

exif = Image.Exif()
exif.get_ifd(0x8769).update({
    0x829A: 1 / 250,  # exposure time
    0x829D: 2.8,  # f-number
    0x8827: 100,  # ISO
    0x9202: 2.8,  # aperture
    0x9204: 0.0,  # exposure bias
    0x920A: 35.0,  # focal length
    0xA002: W, 0xA003: H,
    0xA405: 35,  # focal length on 35 mm film
    0xA433: "Sample",  # maker and lens, invented
    0xA434: "Field One back camera 35mm f/2.8",
})
target = Path(__file__).with_name("photo.jpg")
image.save(target, quality=92, optimize=True, exif=exif)
print(f"{target} ({target.stat().st_size // 1024} KB)")
