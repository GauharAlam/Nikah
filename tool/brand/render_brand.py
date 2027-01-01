"""Draws the MyQalb mark and writes every logo and icon file the app uses.

The mark is the Arabic word qalb, heart, written so that its last letter and a
gold stroke close into a heart. It is traced from the design chosen on 1 January
2027, so it is pure shapes and stays sharp at any size.

Below about 40 px the letters cannot be read. There, in a browser tab and the
phone's status bar, only the heart is drawn: see small_mark.

Run from the repository root:
    python3 tool/brand/render_brand.py           # the app's files
    python3 tool/brand/render_brand.py --sites   # also the landing site and admin

The landing site and admin panel are styled separately, so their copies of the
logo change only when asked, with --sites.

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

# The palette of the app, from lib/theme/app_theme.dart.
# GOLD is the mark on dark surfaces, BRAND the mark on light ones, and WASH the
# dark teal of the tiles.
GOLD = ('#FCE3AE', '#F7CB73', '#E3AC45')
BRAND = '#0B6B65'
WASH = ('#042322', '#06302F', '#12625D')

# The mark, in its own units. WORD is qalb with its three dots, CURVE the gold
# stroke. Together they lie between BOX's two corners.
WORD = (
    'M288.3 200.5C280.3 191.1 273.5 180.5 264.7 171.6C235.2 141.8 192.7 128.8 151.5 137.4C8.6 167 39.8 381.8 217.8 '
    '354.0C251.4 348.7 284.9 336.2 312.7 316.3C325.7 307 337.4 295.9 347.9 283.9C353.1 278 357.7 271.6 363.2 266.1C366.3 '
    '275.1 364.9 286.3 371.3 294.6C389.7 318.2 418 294.2 422.9 272.5C427 254.5 418.2 188.9 415.9 167.0C415 158.2 412.1 147.4 '
    '413.8 138.7C416 127.6 426 116.3 434.4 109.3C438.2 119.2 438.1 131.6 439.1 142.5C440.9 163.9 444.9 251.6 452.4 '
    '264.9C469.5 295.5 512.4 267.2 513.6 256.1C513.7 255.2 513 254.3 513.1 253.8C507.3 255.9 500.7 260.2 493.9 260.1C460.6 '
    '259.6 474.6 203.1 493.4 192.1C498.2 189.2 503.2 188.4 508.7 189.5C517.6 191.1 524.6 198.3 529 205.7C552 244.5 515 320 '
    '468.5 321.0C460.1 321.2 452 319.2 445.2 314.1C439.3 309.6 435.6 302.8 431.7 296.6C427 307.2 423.7 318.4 417 328.1C403.9 '
    '347.4 378.4 362 359.2 341.0C354 335.4 351.8 327.6 348.7 321.1C323.7 347.7 297.4 366.6 264 381.6C227.9 397.8 187.5 405.3 '
    '148.5 396.5C47.6 373.8 -13.9 250.6 40.7 159.2C90.6 75.6 230.4 58.6 277.3 154.6C283.9 168.3 289.6 185.4 288.3 '
    '200.5ZM247.9 436.3Q244.5 433.3 247.2 429.7L267.1 403.6Q269.8 400 273.2 403.0L296.6 423.7Q300 426.7 297.2 430.3L277 '
    '456.0Q274.2 459.5 270.8 456.5ZM460.9 152.5Q457.5 149.5 460.1 145.8L473.3 126.7Q475.9 123 479.2 126.0L492.1 137.8Q495.4 '
    '140.9 493.2 144.8L481.4 165.6Q479.2 169.5 475.9 166.4ZM502.6 147.0Q499.5 143.7 502 140.0L513.7 122.7Q516.3 119 519.5 '
    '122.1L534.7 136.6Q538 139.7 535.4 143.4L522.7 161.8Q520.2 165.5 517.1 162.2ZM488.8 225.5A8.3 5.6 0 1 0 505.4 225.5A8.3 '
    '5.6 0 1 0 488.8 225.5Z'
)
CURVE = (
    'M331.6 472.1C336.1 461.5 347.4 452.1 356 444.0C389 412.4 428.2 389.5 464.4 362.2C512 326.3 552.6 278 565.7 218.7C599.5 '
    '65.2 444 11.8 342.8 110.8C325.6 127.6 311.7 147.9 301.3 169.6C297.5 177.8 294.7 186.7 290 194.3C289.7 147.5 315.9 100.7 '
    '348.5 68.8C378.6 39.5 417.7 19.6 460.2 19.1C494.4 18.7 526.7 30.2 552 53.3C632.8 126.6 604 251.7 539 324.5C502 366 455.4'
    ' 393.8 408.3 422.1C394.7 430.3 381.2 438.5 368.1 447.4C356.3 455.4 344.5 466.6 331.6 472.1Z'
)
BOX = (20.0, 19.0, 602.0, 472.0)
MARK_W = BOX[2] - BOX[0]
MARK_H = BOX[3] - BOX[1]


def mark(word, curve, scale, cx, cy):
    """The word and the stroke that closes it, centred on (cx, cy)."""
    return f'''
  <g transform="translate({cx} {cy}) scale({scale}) translate({-(BOX[0] + BOX[2]) / 2} {-(BOX[1] + BOX[3]) / 2})" fill-rule="evenodd">
    <path d="{WORD}" fill="{word}"/>
    <path d="{CURVE}" fill="{curve}"/>
  </g>'''


def small_mark(left, right, size, share):
    """Only the heart, in two strokes, for the smallest sizes. Its width is [share] of the canvas."""
    scale = share * size / 90
    return f'''
  <g transform="translate({size / 2} {size / 2}) scale({scale}) translate(-50 -48)" fill="none" stroke-width="13" stroke-linecap="round" stroke-linejoin="round">
    <path d="M45 35C40 17 11.5 18 11.5 43C11.5 58 24 68 38 77" stroke="{left}"/>
    <path d="M56 30C62 10 88.5 12 88.5 38C88.5 60 66 70 51 86" stroke="{right}"/>
  </g>'''


def svg(size, body, background=''):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">
  <defs>
    <linearGradient id="gold" gradientUnits="userSpaceOnUse" x1="330" y1="20" x2="560" y2="470">
      <stop offset="0" stop-color="{GOLD[0]}"/><stop offset="0.5" stop-color="{GOLD[1]}"/><stop offset="1" stop-color="{GOLD[2]}"/>
    </linearGradient>
    <linearGradient id="wash" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="{WASH[0]}"/><stop offset="0.5" stop-color="{WASH[1]}"/><stop offset="1" stop-color="{WASH[2]}"/>
    </linearGradient>
  </defs>{background}{body}
</svg>
'''


# The word and the stroke: on dark surfaces, and on light ones.
ON_DARK = ('#FFFFFF', 'url(#gold)')
ON_LIGHT = (BRAND, GOLD[2])


def fitted(size, colours, share):
    """The mark alone, its width [share] of the canvas, on transparency."""
    return svg(size, mark(*colours, share * size / MARK_W, size / 2, size / 2))


def adaptive_foreground(size):
    # Android masks the icon to a circle or squircle 66/108 of the canvas
    # across. The mark's diagonal stays inside that circle.
    diagonal = math.hypot(MARK_W, MARK_H)
    return svg(size, mark(*ON_DARK, 0.61 * size / diagonal, size / 2, size / 2))


def tile(size, radius):
    return f'\n  <rect width="{size}" height="{size}" rx="{radius}" fill="url(#wash)"/>'


def legacy_icon(size):
    """The full icon for Android 7 and older: the dark teal tile with the mark."""
    return svg(size, mark(*ON_DARK, 0.76 * size / MARK_W, size / 2, size / 2), tile(size, size * 0.22))


def store_icon(size):
    """Square and unrounded: Play and the web mask it themselves."""
    return svg(size, mark(*ON_DARK, 0.70 * size / MARK_W, size / 2, size / 2), tile(size, 0))


def tab_icon(size):
    """A browser tab: the heart alone on the tile."""
    return svg(size, small_mark('#FFFFFF', GOLD[1], size, 0.74), tile(size, size * 0.22))


def outputs(sites):
    res = 'android/app/src/main/res'
    densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    files = {
        'assets/brand/nikah-logo.png': fitted(512, ON_DARK, 0.80),
        'assets/brand/nikah-word-light.png': fitted(256, ON_DARK, 0.92),
        'assets/brand/nikah-word-dark.png': fitted(256, ON_LIGHT, 0.92),
        f'{res}/drawable-nodpi/launch_logo.png': fitted(480, ON_DARK, 0.56),
        'web/icons/Icon-192.png': store_icon(192),
        'web/icons/Icon-512.png': store_icon(512),
        'web/icons/Icon-maskable-192.png': store_icon(192),
        'web/icons/Icon-maskable-512.png': store_icon(512),
        'web/favicon.png': tab_icon(32),
        'tool/brand/out/play-store-icon-512.png': store_icon(512),
    }
    if sites:
        files['landing/img/share.png'] = store_icon(512)
        files['admin/public/logo.png'] = legacy_icon(512)
        files['admin/public/favicon.png'] = tab_icon(64)
    for name, factor in densities.items():
        files[f'{res}/mipmap-{name}/ic_launcher_foreground.png'] = adaptive_foreground(int(108 * factor))
        files[f'{res}/mipmap-{name}/ic_launcher.png'] = legacy_icon(int(48 * factor))
        # The phone's status bar. Android uses only its shape and colours it itself.
        files[f'{res}/drawable-{name}/ic_notification.png'] = svg(int(24 * factor), small_mark('#FFFFFF', '#FFFFFF', int(24 * factor), 0.90))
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
    sites = '--sites' in sys.argv[1:]
    out = os.path.join(ROOT, 'tool/brand/out')
    os.makedirs(out, exist_ok=True)
    svgs = {
        'tool/brand/out/nikah-mark.svg': fitted(512, ON_DARK, 0.80),
        'tool/brand/out/nikah-icon.svg': store_icon(512),
        'tool/brand/out/nikah-tab.svg': tab_icon(64),
    }
    if sites:
        # The websites carry their own copies; the names are the ones they link.
        svgs['landing/img/nikah-mark-gold.svg'] = fitted(512, ON_DARK, 0.80)
        svgs['admin/public/mark.svg'] = fitted(512, ON_DARK, 0.80)
        svgs['landing/img/nikah-icon.svg'] = legacy_icon(512)
        svgs['landing/img/favicon.svg'] = tab_icon(64)
    for path, text in svgs.items():
        with open(os.path.join(ROOT, path), 'w') as f:
            f.write(text)
        print(f' svg  {path}')
    with tempfile.TemporaryDirectory() as work:
        for path, text in outputs(sites).items():
            size = int(text.split('width="', 1)[1].split('"', 1)[0])
            render(text, size, os.path.join(ROOT, path), work)
            print(f'{size:>4}  {path}')


if __name__ == '__main__':
    main()
