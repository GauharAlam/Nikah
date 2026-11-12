"""Draws the Nikah mark and writes every logo and icon file the app uses.

The mark is two pointed mihrab arches that overlap. Where they meet they form
a solid door: two people and two families, one home. It is pure geometry, so
it stays sharp from a 48 px launcher icon to a store banner.

Run from the repository root:
    python3 tool/brand/render_brand.py

It needs Google Chrome, which renders each SVG to a PNG. The SVGs are written
to tool/brand/out/ so a designer can open them in any vector editor.
"""

import math
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'

GOLD = ('#EDD47A', '#D9BA58', '#A8862F')
GREEN = '#185A42'
WASH = ('#08251B', '#0D3327', '#185A42')

# The mark, in its own units. Each arch is an equilateral pointed arch: two
# arcs whose radius is the arch's width.
ARCH_W = 200.0
OFFSET = 80.0
SIDE = 150.0
STROKE = 24.0
# The space between the door and the arches, so the three shapes stay distinct.
GAP = 16.0
RISE = ARCH_W * math.sin(math.radians(60))
MARK_W = ARCH_W + OFFSET
MARK_H = RISE + SIDE


def arch(x0, top, closed):
    """A pointed arch whose left side is at x0 and apex at y=top."""
    x1 = x0 + ARCH_W
    spring = top + RISE
    base = top + MARK_H
    apex = x0 + ARCH_W / 2
    d = (f'M {x0:.2f} {base:.2f} L {x0:.2f} {spring:.2f} '
         f'A {ARCH_W} {ARCH_W} 0 0 1 {apex:.2f} {top:.2f} '
         f'A {ARCH_W} {ARCH_W} 0 0 1 {x1:.2f} {spring:.2f} '
         f'L {x1:.2f} {base:.2f}')
    return d + ' Z' if closed else d


def mark(fill_id, scale, cx, cy):
    """The two arches and their shared door, centred on (cx, cy)."""
    left = -MARK_W / 2
    top = -MARK_H / 2
    arches = f'<path d="{arch(left, top, False)}"/><path d="{arch(left + OFFSET, top, False)}"/>'
    return f'''
  <g transform="translate({cx} {cy}) scale({scale})">
    <clipPath id="door"><path d="{arch(left, top, True)}"/></clipPath>
    <mask id="gap" maskUnits="userSpaceOnUse" x="{left - 40}" y="{top - 40}" width="{MARK_W + 80}" height="{MARK_H + 80}">
      <rect x="{left - 40}" y="{top - 40}" width="{MARK_W + 80}" height="{MARK_H + 80}" fill="white"/>
      <g fill="none" stroke="black" stroke-width="{STROKE + 2 * GAP}" stroke-linejoin="round">{arches}</g>
    </mask>
    <g mask="url(#gap)">
      <path d="{arch(left + OFFSET, top, True)}" fill="url(#{fill_id})" clip-path="url(#door)"/>
    </g>
    <g fill="none" stroke="url(#{fill_id})" stroke-width="{STROKE}" stroke-linejoin="round">{arches}</g>
  </g>'''


def svg(size, body, background=''):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">
  <defs>
    <linearGradient id="gold" gradientUnits="userSpaceOnUse" x1="{-MARK_W / 2}" y1="{-MARK_H / 2}" x2="{MARK_W * 0.2}" y2="{MARK_H / 2}">
      <stop offset="0" stop-color="{GOLD[0]}"/><stop offset="0.5" stop-color="{GOLD[1]}"/><stop offset="1" stop-color="{GOLD[2]}"/>
    </linearGradient>
    <linearGradient id="green" gradientUnits="userSpaceOnUse" x1="0" y1="{-MARK_H / 2}" x2="0" y2="{MARK_H / 2}">
      <stop offset="0" stop-color="{GREEN}"/><stop offset="1" stop-color="{GREEN}"/>
    </linearGradient>
    <linearGradient id="wash" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="{WASH[0]}"/><stop offset="0.5" stop-color="{WASH[1]}"/><stop offset="1" stop-color="{WASH[2]}"/>
    </linearGradient>
  </defs>{background}{body}
</svg>
'''


def fitted(size, fill, share):
    """The mark alone, its height [share] of the canvas, on transparency."""
    return svg(size, mark(fill, share * size / MARK_H, size / 2, size / 2))


def adaptive_foreground(size):
    # Android masks the icon to a circle or squircle 66/108 of the canvas
    # across. The mark's diagonal stays inside that circle.
    diagonal = math.hypot(MARK_W, MARK_H)
    scale = 0.60 * size / diagonal
    return svg(size, mark('gold', scale, size / 2, size / 2))


def legacy_icon(size):
    """The full icon for Android 7 and older: the green tile with the mark."""
    radius = size * 0.22
    tile = f'\n  <rect width="{size}" height="{size}" rx="{radius}" fill="url(#wash)"/>'
    return svg(size, mark('gold', 0.58 * size / MARK_H, size / 2, size / 2), tile)


def store_icon(size):
    """Square and unrounded: Play and the web mask it themselves."""
    tile = f'\n  <rect width="{size}" height="{size}" fill="url(#wash)"/>'
    return svg(size, mark('gold', 0.56 * size / MARK_H, size / 2, size / 2), tile)


def outputs():
    res = 'android/app/src/main/res'
    densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    files = {
        'assets/brand/nikah-logo.png': fitted(512, 'gold', 0.80),
        'assets/brand/nikah-word-gold.png': fitted(256, 'gold', 0.86),
        'assets/brand/nikah-word-green.png': fitted(256, 'green', 0.86),
        f'{res}/drawable-nodpi/launch_logo.png': fitted(480, 'gold', 0.42),
        'web/icons/Icon-192.png': store_icon(192),
        'web/icons/Icon-512.png': store_icon(512),
        'web/icons/Icon-maskable-192.png': store_icon(192),
        'web/icons/Icon-maskable-512.png': store_icon(512),
        'web/favicon.png': legacy_icon(32),
        'tool/brand/out/play-store-icon-512.png': store_icon(512),
    }
    for name, factor in densities.items():
        files[f'{res}/mipmap-{name}/ic_launcher_foreground.png'] = adaptive_foreground(int(108 * factor))
        files[f'{res}/mipmap-{name}/ic_launcher.png'] = legacy_icon(int(48 * factor))
    return files


def render(svg_text, size, target, work):
    page = os.path.join(work, 'page.html')
    with open(page, 'w') as f:
        f.write('<!doctype html><html><head><style>html,body{margin:0;background:transparent}'
                'svg{display:block}</style></head><body>' + svg_text + '</body></html>')
    shot = os.path.join(work, 'shot.png')
    subprocess.run([
        CHROME, '--headless', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
        '--default-background-color=00000000', f'--window-size={size},{size}',
        f'--screenshot={shot}', 'file://' + page,
    ], check=True, capture_output=True)
    os.makedirs(os.path.dirname(target), exist_ok=True)
    shutil.move(shot, target)


def main():
    if not os.path.exists(CHROME):
        sys.exit('Google Chrome is needed to render the PNGs.')
    out = os.path.join(ROOT, 'tool/brand/out')
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'nikah-mark-gold.svg'), 'w') as f:
        f.write(fitted(512, 'gold', 0.80))
    with open(os.path.join(out, 'nikah-icon.svg'), 'w') as f:
        f.write(store_icon(512))
    with tempfile.TemporaryDirectory() as work:
        for path, text in outputs().items():
            size = int(text.split('width="', 1)[1].split('"', 1)[0])
            render(text, size, os.path.join(ROOT, path), work)
            print(f'{size:>4}  {path}')


if __name__ == '__main__':
    main()
