#!/usr/bin/env python3
"""Makes the pictures of the app for the landing website.

    python3 tool/landing/make_screens.py

It draws the real screens (app_screens.dart), then writes landing/img/app/*.webp.
Run it again when a screen on the site changes in the app, then look at the
pictures before you publish. It needs Flutter, Pillow and nothing else.

The people are examples. Their photos are soft shapes made here and blurred until
only light and colour are left, like the app's own "Photo masked" copy.
"""
import os
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'landing/img/app'

# Screens the site shows whole: name in app_screens.dart -> file name on the site.
SCREENS = {
    'today-1': 'today', 'proposals': 'proposals', 'chat-family': 'chat', 'questions': 'questions',
    'journey': 'journey', 'decision': 'decision', 'agreed': 'agreed', 'chat-warning': 'warning',
    'family': 'family', 'answer': 'answer', 'preferences': 'preferences',
}
# The moving part of Today, for the small demo at the top of the home page. The
# same numbers are in landing/styles.css (.demo-deck).
DECK = (0, 150, 390, 758)
CARDS = {'today-1': 'card-yusuf', 'today-2': 'card-zayd', 'today-3': 'card-omar'}

PEOPLE = {
    'yusuf': dict(bg=[(214, 226, 205), (150, 176, 140)], skin=(196, 150, 118), hair=(38, 28, 24), cloth=(238, 236, 226), beard=True),
    'zayd': dict(bg=[(196, 206, 214), (120, 138, 150)], skin=(176, 128, 96), hair=(26, 22, 22), cloth=(52, 74, 92), beard=True),
    'omar': dict(bg=[(236, 222, 196), (196, 168, 126)], skin=(206, 162, 130), hair=(52, 36, 28), cloth=(70, 96, 62), beard=False),
}


def portrait(name, look):
    """A person who does not exist: a few shapes, blurred."""
    w, h, cx = 720, 900, 372
    random.seed(name)
    picture = Image.new('RGB', (w, h))
    draw = ImageDraw.Draw(picture)
    top, bottom = look['bg']
    for y in range(h):
        draw.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * y / h) for a, b in zip(top, bottom)))
    for _ in range(9):
        x, y, r = random.randint(0, w), random.randint(0, h // 2), random.randint(50, 140)
        draw.ellipse([x - r, y - r, x + r, y + r], fill=random.choice([(255, 252, 240), (110, 140, 96), (228, 214, 180)]))
    picture = picture.filter(ImageFilter.GaussianBlur(46))
    draw = ImageDraw.Draw(picture)
    skin, hair = look['skin'], look['hair']
    draw.rounded_rectangle([cx - 250, 610, cx + 250, h + 200], 170, fill=look['cloth'])
    draw.polygon([(cx - 60, 600), (cx + 60, 600), (cx, 720)], fill=skin)
    draw.rounded_rectangle([cx - 62, 520, cx + 62, 660], 40, fill=tuple(int(c * .86) for c in skin))
    draw.ellipse([cx - 138, 215, cx + 138, 470], fill=hair)
    draw.ellipse([cx - 116, 262, cx + 116, 590], fill=skin)
    draw.pieslice([cx - 128, 220, cx + 128, 420], 180, 360, fill=hair)
    if look['beard']:
        draw.pieslice([cx - 116, 372, cx + 116, 604], 8, 172, fill=hair)
        draw.ellipse([cx - 44, 480, cx + 44, 512], fill=tuple(int(c * .8) for c in skin))
    for side in (-1, 1):
        draw.ellipse([cx + side * 48 - 22, 392, cx + side * 48 + 22, 412], fill=hair)
    return picture.filter(ImageFilter.GaussianBlur(30))


def main():
    flutter = shutil.which('flutter')
    if not flutter:
        sys.exit('flutter was not found')
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        for name, look in PEOPLE.items():
            portrait(name, look).save(work / f'{name}.png')
        # BACKEND=firebase turns off the parts that only the demo build has.
        env = {**os.environ, 'LANDING_OUT': folder, 'FLUTTER_ROOT': str(Path(flutter).resolve().parents[1])}
        subprocess.run([flutter, 'test', '--dart-define=BACKEND=firebase', 'tool/landing/app_screens.dart'], cwd=ROOT, env=env, check=True)
        OUT.mkdir(parents=True, exist_ok=True)
        for source, target in SCREENS.items():
            Image.open(work / f'{source}.png').convert('RGB').save(OUT / f'{target}.webp', quality=84, method=6)
        for source, target in CARDS.items():
            box = tuple(2 * n for n in DECK)
            Image.open(work / f'{source}.png').convert('RGB').crop(box).save(OUT / f'{target}.webp', quality=84, method=6)
    for file in sorted(OUT.glob('*.webp')):
        print(f'{file.stat().st_size // 1024:4d} KB  {file.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
