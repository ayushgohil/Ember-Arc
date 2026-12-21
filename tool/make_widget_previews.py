"""Draw the illustrative Android widget picker previews.

From the repo root: python3 tool/make_widget_previews.py (Pillow required).
The real cards are rendered from data in lib/widgets/card_painter.dart.
Previews intentionally use sample values and mirror the default dark style.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

S = 3
W = 400
BG = "#201A18"
INK = "#FF7848"
TEXT = "#FFF2E8"
MUTED = "#CCBDB3"
TRACK = "#50312A"
ROW = "#322923"
OUT = Path("android/app/src/main/res/drawable-nodpi")
OUT.mkdir(parents=True, exist_ok=True)


def font(size, bold=True):
    for name in (
        "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf",
        "LiberationSans-Bold.ttf" if bold else "LiberationSans-Regular.ttf",
    ):
        try:
            return ImageFont.truetype(name, size * S)
        except OSError:
            continue
    return ImageFont.load_default()


def px(v):
    return round(v * S)


def box(*coords):
    return tuple(px(v) for v in coords)


def canvas(height=W):
    img = Image.new("RGBA", (px(W), px(height)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box(0, 0, W - 1, height - 1), radius=px(30), fill=BG)
    return img, d


def text(d, value, x, y, size=26, color=TEXT, align="mm", bold=True):
    d.text(box(x, y), value, font=font(size, bold), fill=color, anchor=align)


def line(d, points, color, width):
    d.line([box(*p) for p in points], fill=color, width=px(width), joint="curve")


def circle(d, x, y, r, **kwargs):
    d.ellipse(box(x-r, y-r, x+r, y+r), **kwargs)


def ring(d, x, y, r, width, share, ink=INK):
    bounds = box(x-r, y-r, x+r, y+r)
    d.ellipse(bounds, outline=TRACK, width=px(width))
    if share >= 1:
        d.ellipse(bounds, outline=ink, width=px(width))
    elif share > 0:
        d.arc(bounds, -90, -90 + 360 * share, fill=ink, width=px(width))


def book(d, x, y, color=INK, size=22):
    # A simple pictogram, independent of the font installed by the OS.
    line(d, [(x, y-size/2), (x-size/2, y-size/2-2), (x-size/2, y+size/2-2),
             (x, y+size/2), (x+size/2, y+size/2-2), (x+size/2, y-size/2-2),
             (x, y-size/2), (x, y+size/2)], color, 3)


def check(d, x, y, color=INK, size=20):
    line(d, [(x-size*.45, y), (x-size*.12, y+size*.35), (x+size*.55, y-size*.4)], color, 4)


def header(d, title, subtitle):
    d.rounded_rectangle(box(24, 20, 66, 62), radius=px(13), fill=TRACK)
    book(d, 45, 41)
    text(d, title, 77, 41, 30, align="lm")
    text(d, subtitle, 24, 80, 24, MUTED, align="lm")


def save(img, name, height=W):
    img.resize((W, height), Image.Resampling.LANCZOS).save(OUT / f"ember_preview_{name}.png", optimize=True)


img, d = canvas()
header(d, "Read", "Current streak")
# Flame silhouette for this illustrative preview.
d.polygon([box(200, 114), box(216, 132), box(214, 146), box(200, 154),
           box(185, 145), box(186, 132), box(195, 137)], fill=INK)
text(d, "12", 200, 214, 132, INK)
text(d, "days", 200, 297, 29)
text(d, "Completed", 200, 349, 25, MUTED)
save(img, "streak")

img, d = canvas()
header(d, "Read", "Today")
ring(d, 200, 205, 99, 21, .7)
text(d, "70%", 200, 205, 51)
text(d, "7/10 pages", 200, 324, 29)
text(d, "Partial", 200, 361, 23, MUTED)
save(img, "ring")

img, d = canvas()
header(d, "Read", "Week · 2 done")
for i, share in enumerate([1, .8, 1, .35, .7, None, None]):
    x = 24 + (352 / 7) * (i + .5)
    if share is None:
        line(d, [(x-7, 305), (x+7, 305)], MUTED, 3)
    else:
        d.rounded_rectangle(box(x-13, 118, x+13, 310), radius=px(13), fill=TRACK)
        d.rounded_rectangle(box(x-13, 310-192*share, x+13, 310), radius=px(13), fill=INK)
    text(d, "MTWTFSS"[i], x, 340, 25, INK if i == 4 else MUTED)
    if i == 4:
        circle(d, x, 365, 4, fill=INK)
save(img, "week")

img, d = canvas()
for y in [125, 215, 305]:
    line(d, [(28, y), (372, y)], TRACK, 2)
shares = [0, .1, .1, .5, .3, .8, .4, .6, 1, .6, .7, 1, 1, .5, 1, 1, .8, .9, 1, 1, 1, .8, 1, 1, .9, .6, .8, .7, 1, .7]
header(d, "Read", f"Last 30 days · {shares.count(1)} done")
pts = [(28 + 344*i/29, 305-180*v) for i, v in enumerate(shares)]
line(d, pts, INK, 7)
circle(d, *pts[-1], 9, fill=INK)
text(d, "20 Oct 26", 28, 347, 23, MUTED, align="lm")
text(d, "Today", 372, 347, 23, align="rm")
save(img, "trend")

img, d = canvas()
header(d, "Read", "Nov 2026 · 10 done")
pitch = 352/7
for i, letter in enumerate("MTWTFSS"):
    text(d, letter, 24+pitch*(i+.5), 113, 22, MUTED)
for day in range(1, 31):
    i = day + 5
    x, y = 24+pitch*(i%7+.5), 148+42*(i//7)
    done = day in [1, 2, 3, 5, 6, 8, 12, 13, 15, 17]
    if done or day == 18 or day == 16:
        d.rounded_rectangle(box(x-21, y-18, x+21, y+19), radius=px(11),
                            fill=INK if done else TRACK, outline=INK if not done else None, width=px(2))
    text(d, str(day), x, y-3, 22, BG if done else TEXT if day <= 18 else "#76665D")
    if day < 18 and not done and day != 16:
        line(d, [(x-3, y+9), (x+3, y+15)], MUTED, 2)
        line(d, [(x+3, y+9), (x-3, y+15)], MUTED, 2)
save(img, "month")

img, d = canvas()
text(d, "My habits", 24, 33, 29, align="lm")
text(d, "2 of 6 done", 376, 33, 23, MUTED, align="rm")
for i, (name, share, color) in enumerate([
    ("Study", .6, "#85B7FF"), ("Water", .3, "#7AD7BF"),
    ("Walk", .8, "#F4CD81"), ("Stretch", 0, "#CBA9FF"),
    ("Read", 1, INK), ("Journal", 1, "#FF98A5"),
]):
    x, y = (110 if i % 2 == 0 else 290), 96+(i//2)*106
    ring(d, x, y, 33, 8, share, color)
    if share == 1:
        check(d, x, y, color)
    else:
        book(d, x, y, color, size=20)
    text(d, name, x, y+48, 24)
save(img, "grid")

img, d = canvas(250)
ring(d, 44, 32, 15, 4, .82)
d.polygon([box(44, 23), box(49, 31), box(48, 37), box(44, 40), box(39, 37), box(39, 31), box(42, 33)], fill=TEXT)
text(d, "Ember Arc", 66, 32, 18, INK, align="lm")
text(d, "2 of 5 done", 24, 68, 29, align="lm")
d.rounded_rectangle(box(24, 92, 376, 100), radius=px(4), fill=TRACK)
d.rounded_rectangle(box(24, 92, 24+352*.4, 100), radius=px(4), fill=INK)
for i, label in enumerate(["○ Read", "○ Workout  29/45 min", "○ Water  1500/2000 ml", "+2 more"]):
    y = 112 + i * 32
    d.rounded_rectangle(box(24, y, 376, y+28), radius=px(8), fill=ROW)
    text(d, label, 36, y+14, 19, INK if i == 3 else TEXT, align="lm", bold=False)
save(img, "list", 250)
print("Seven widget picker previews written.")
