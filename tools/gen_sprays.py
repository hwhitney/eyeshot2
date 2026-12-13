"""Draws the eye-test sprays (no downloads, no photographs).

    python tools/gen_sprays.py

Output (committed): art/sprays/plate.png, amsler.png, tumbling.png, landolt.png, snellen.png
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "sprays"))
random.seed(20)
INK = (24, 22, 34, 255)
VIOLET = (87, 54, 217, 255)


def font(size):
    for path in ("C:/Windows/Fonts/arialbd.ttf", "/Library/Fonts/Arial Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


# --- a dot plate in the manner of a colour-vision test: "20" in warm dots on a field of green ones
S = 512
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).text((S / 2, S / 2 + 6), "20", font=font(250), fill=255, anchor="mm")
plate = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(plate)
dots = []
for _ in range(60000):
    r = random.choice((5, 6, 7, 8, 9, 11, 13, 16))
    a, rad = random.uniform(0, math.tau), 244 * math.sqrt(random.random())
    x, y = S / 2 + math.cos(a) * rad, S / 2 + math.sin(a) * rad
    if math.hypot(x - S / 2, y - S / 2) + r > 246:
        continue
    if any((x - px) ** 2 + (y - py) ** 2 < (r + pr + 1.5) ** 2 for px, py, pr in dots):
        continue
    dots.append((x, y, r))
    warm = mask.getpixel((int(x), int(y))) > 128
    shade = random.choice(((222, 104, 62), (236, 138, 74), (204, 84, 70), (240, 160, 96)) if warm
                          else ((112, 150, 78), (146, 168, 92), (92, 132, 86), (168, 180, 112), (128, 142, 70)))
    d.ellipse((x - r, y - r, x + r, y + r), fill=shade + (255,))
plate.save(os.path.join(OUT, "plate.png"))

# --- Amsler grid: a white card, a black grid, the fixation dot, and one patch where the lines bend
card = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(card)
d.rounded_rectangle((16, 16, S - 16, S - 16), 18, fill=(244, 243, 238, 255), outline=INK, width=6)


def bent(x, y):
    """Lines near the patch are pulled toward its centre, the way a swollen macula draws them."""
    cx, cy, reach = 330.0, 190.0, 95.0
    dist = math.hypot(x - cx, y - cy)
    pull = 0.42 * math.exp(-(dist / reach) ** 2 * 2.2)
    return x + (cx - x) * pull, y + (cy - y) * pull


for k in range(1, 20):
    v = 16 + k * (S - 32) / 20.0
    for horizontal in (False, True):
        pts = []
        for i in range(0, 121):
            t = 16 + i * (S - 32) / 120.0
            pts.append(bent(t, v) if horizontal else bent(v, t))
        d.line(pts, fill=INK, width=3 if k == 10 else 2)
d.ellipse((S / 2 - 11, S / 2 - 11, S / 2 + 11, S / 2 + 11), fill=INK)
card.save(os.path.join(OUT, "amsler.png"))

# --- tumbling E: three rows, each smaller, each E turned a different way
e_card = Image.new("RGBA", (S, 400), (0, 0, 0, 0))
d = ImageDraw.Draw(e_card)


def letter_e(cx, cy, size, turn):
    u = size / 5.0
    bars = [(-2.5, -2.5, 2.5, -1.5), (-2.5, -0.5, 2.5, 0.5), (-2.5, 1.5, 2.5, 2.5), (-2.5, -2.5, -1.5, 2.5)]
    for x0, y0, x1, y1 in bars:
        corners = []
        for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
            for _ in range(turn):
                x, y = -y, x
            corners.append((cx + x * u, cy + y * u))
        d.polygon(corners, fill=VIOLET)


for row, (size, turns) in enumerate(((130, (0, 1, 3)), (84, (2, 0, 1, 3)), (52, (1, 3, 0, 2, 1)))):
    y = (80, 212, 318)[row]
    n = len(turns)
    for i, turn in enumerate(turns):
        letter_e(S / 2 + (i - (n - 1) / 2.0) * size * 1.45, y, size, turn)
e_card.save(os.path.join(OUT, "tumbling.png"))

# --- Landolt C: broken rings; which way is the gap?
c_card = Image.new("RGBA", (S, 300), (0, 0, 0, 0))
d = ImageDraw.Draw(c_card)
for i, (cx, size, gap) in enumerate(((120, 200, 0), (310, 130, 90), (440, 84, 225))):
    cy = 150
    d.ellipse((cx - size / 2, cy - size / 2, cx + size / 2, cy + size / 2), fill=INK)
    inner = size * 0.3
    d.ellipse((cx - inner, cy - inner, cx + inner, cy + inner), fill=(0, 0, 0, 0))
    # the gap is a fifth of the ring's height, cut straight through the stroke
    a = math.radians(gap)
    ux, uy = math.cos(a), -math.sin(a)
    px, py = -uy, ux
    w = size / 10.0
    d.polygon([(cx + px * w, cy + py * w), (cx + ux * size + px * w, cy + uy * size + py * w),
               (cx + ux * size - px * w, cy + uy * size - py * w), (cx - px * w, cy - py * w)], fill=(0, 0, 0, 0))
    d.ellipse((cx - inner, cy - inner, cx + inner, cy + inner), fill=(0, 0, 0, 0))
c_card.save(os.path.join(OUT, "landolt.png"))
# --- Snellen chart: six rows, each smaller, all of them inside the card
chart = Image.new("RGBA", (400, 512), (0, 0, 0, 0))
d = ImageDraw.Draw(chart)
d.rounded_rectangle((8, 8, 392, 504), 16, fill=(244, 243, 238, 255), outline=INK, width=6)
y = 30
for letters, size in (("E", 138), ("F P", 92), ("T O Z", 70), ("L P E D", 52), ("P E C F D", 40), ("E D F C Z P", 30)):
    d.text((200, y), letters, font=font(size), fill=INK, anchor="mt")
    y += int(size * 0.74) + 20
assert y - 20 < 490, y
chart.save(os.path.join(OUT, "snellen.png"))
print("sprays written to", OUT)
