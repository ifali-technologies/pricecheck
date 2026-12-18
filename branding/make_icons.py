"""Draws the PriceCheck app icons. Run: python make_icons.py (writes PNGs next to this file)."""
import math
import os
from PIL import Image, ImageDraw

OUT = os.path.dirname(os.path.abspath(__file__))
S = 4  # supersampling for smooth edges
N = 1024 * S

WHITE = (255, 255, 255, 255)
AMBER = (251, 191, 36, 255)
TEAL = (15, 118, 110, 255)       # customer app
DARK = (17, 62, 58, 255)          # admin app
TEAL_HI = (20, 150, 138, 255)
DARK_HI = (28, 94, 86, 255)


def canvas():
    return Image.new("RGBA", (N, N), (0, 0, 0, 0))


def finish(img):
    return img.resize((1024, 1024), Image.LANCZOS)


def background(color, hi, rounded=True):
    """Square (or rounded) background with a soft diagonal sheen."""
    img = Image.new("RGBA", (N, N), color)
    sheen = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheen)
    for i in range(0, N, S * 4):  # vertical gradient, lighter at the top
        t = 1 - i / N
        a = int(110 * t * t)
        d.rectangle([0, i, N, i + S * 4], fill=hi[:3] + (a,))
    img = Image.alpha_composite(img, sheen)
    if rounded:
        mask = Image.new("L", (N, N), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, N - 1, N - 1], radius=int(N * 0.22), fill=255)
        out = canvas()
        out.paste(img, (0, 0), mask)
        return out
    return img


def tag_polygon(cx, cy, w, h, angle_deg):
    """A price tag: rectangle with a pointed left end, rotated around (cx, cy)."""
    pts = [(-w / 2 + h / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2 + h / 2, h / 2), (-w / 2, 0)]
    a = math.radians(angle_deg)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts], a


def draw_tag(d, cx, cy, w, h, angle, fill, hole_fill):
    poly, a = tag_polygon(cx, cy, w, h, angle)
    d.polygon(poly, fill=fill)
    # round the corners a bit by drawing circles at the square end
    r = h * 0.12
    hx, hy = -w / 2 + h * 0.55, 0  # hole near the point
    x = cx + hx * math.cos(a) - hy * math.sin(a)
    y = cy + hx * math.sin(a) + hy * math.cos(a)
    d.ellipse([x - r, y - r, x + r, y + r], fill=hole_fill)


def glyph_customer(img, scale=1.0, ox=0, oy=0):
    """White shopping bag with an amber price tag hanging on it."""
    d = ImageDraw.Draw(img)
    u = N / 1024 * scale
    cx, cy = N / 2 + ox, N / 2 + oy

    def P(x, y):
        return (cx + x * u, cy + y * u)

    # handle
    lw = int(30 * u)
    d.arc([*P(-100, -250), *P(100, -50)], 180, 360, fill=WHITE, width=lw)
    d.line([P(-100, -150), P(-100, -95)], fill=WHITE, width=lw)
    d.line([P(100, -150), P(100, -95)], fill=WHITE, width=lw)
    # bag body (slightly wider at the bottom)
    body = [P(-205, -110), P(205, -110), P(235, 250), P(-235, 250)]
    d.polygon(body, fill=WHITE)
    d.rounded_rectangle([*P(-235, 200), *P(235, 262)], radius=int(26 * u), fill=WHITE)
    # amber tag on the bag
    draw_tag(d, *P(40, 85), 250 * u, 125 * u, -28, AMBER, WHITE)


def glyph_admin(img, scale=1.0, ox=0, oy=0, bg=DARK):
    """White price tag with an amber check badge."""
    d = ImageDraw.Draw(img)
    u = N / 1024 * scale
    cx, cy = N / 2 + ox, N / 2 + oy

    def P(x, y):
        return (cx + x * u, cy + y * u)

    draw_tag(d, *P(-25, -10), 470 * u, 250 * u, -35, WHITE, bg)
    # badge
    bx, by, r = *P(150, 150), 118 * u
    d.ellipse([bx - r - 18 * u, by - r - 18 * u, bx + r + 18 * u, by + r + 18 * u], fill=bg)
    d.ellipse([bx - r, by - r, bx + r, by + r], fill=AMBER)
    lw = int(30 * u)
    pts = [(bx - 52 * u, by + 2 * u), (bx - 14 * u, by + 42 * u), (bx + 56 * u, by - 38 * u)]
    d.line(pts, fill=bg, width=lw, joint="curve")
    for p in (pts[0], pts[2]):
        d.ellipse([p[0] - lw / 2, p[1] - lw / 2, p[0] + lw / 2, p[1] + lw / 2], fill=bg)


def save(img, name):
    finish(img).save(os.path.join(OUT, name))
    print("wrote", name)


for app, color, hi, glyph in (
    ("customer", TEAL, TEAL_HI, lambda im, **k: glyph_customer(im, **k)),
    ("admin", DARK, DARK_HI, lambda im, **k: glyph_admin(im, bg=DARK, **k)),
):
    # full icon (legacy launchers, web, store): rounded square + glyph
    im = background(color, hi)
    glyph(im, scale=0.92)
    save(im, f"{app}_icon.png")
    # adaptive icon parts: full-bleed background + glyph kept inside the 66% safe zone
    save(background(color, hi, rounded=False), f"{app}_bg.png")
    fg = canvas()
    glyph(fg, scale=0.86)
    if app == "admin":  # the check badge needs the background colour around it; draw on solid bg instead
        fg = background(color, hi, rounded=False)
        glyph(fg, scale=0.86)
    save(fg, f"{app}_fg.png")
    # splash logo: glyph only, sized for Android 12's circular splash icon
    sp = canvas()
    if app == "admin":
        sp = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        ImageDraw.Draw(sp).ellipse([N * 0.06, N * 0.06, N * 0.94, N * 0.94], fill=color)
    glyph(sp, scale=0.6)
    save(sp, f"{app}_splash.png")
