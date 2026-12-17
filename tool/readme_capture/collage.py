"""Arrange unmodified screenshots captured by the real Android app."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path('docs/screenshots')
panels = [
    ('home', 'Daily dashboard'),
    ('insights', 'Weekly insights'),
    ('analytics', 'Advanced analytics'),
    ('history', 'Habit history'),
    ('milestones', 'Milestones'),
    ('timer', 'Focus timer'),
]
fontdir = Path('/usr/share/fonts/truetype/dejavu')
def font(size, bold=False):
    return ImageFont.truetype(str(fontdir / ('DejaVuSans-Bold.ttf' if bold else 'DejaVuSans.ttf')), size)
screens = [Image.open(root / 'demo' / f'{name}.png').convert('RGB') for name, _ in panels]
assert len({s.size for s in screens}) == 1, [s.size for s in screens]
for screen in screens:
    assert screen.width >= 720 and screen.height >= 1280
    assert len(screen.getcolors(256) or []) != 1, 'Blank screenshot'
w = 480
h = round(screens[0].height * w / screens[0].width)
margin, gap, top, label = 45, 32, 150, 57
width = 2 * margin + 3 * w + 2 * gap
height = top + (h + label) * 2 + gap + margin
canvas = Image.new('RGB', (width, height), '#191512')
draw = ImageDraw.Draw(canvas)
draw.text((margin, 27), 'EMBER', font=font(46, True), fill='#ff965b')
draw.text((margin, 87), 'Build habits. See your progress.', font=font(28), fill='#f3e9df')
for i, ((name, title), screen) in enumerate(zip(panels, screens)):
    x = margin + i % 3 * (w + gap)
    y = top + i // 3 * (h + label + gap)
    draw.rounded_rectangle((x-2, y-2, x+w+1, y+h+1), radius=8, fill='#564237')
    canvas.paste(screen.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    draw.text((x + w / 2, y + h + 27), title, font=font(24, True), fill='#f3e9df', anchor='mm')
canvas.save(root / 'ember-gallery.png', optimize=True)
