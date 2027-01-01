// Builds the landing site into landing/dist: each page in src/pages is placed
// inside src/layout.html, so the header, the download section and the footer
// live in one file. No dependencies. Run: node landing/build.mjs
import { createHash } from 'node:crypto';
import { cpSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const dist = join(root, 'dist');
const layout = readFileSync(join(root, 'src/layout.html'), 'utf8');
// A fingerprint of each file's contents goes into its link, so a changed file gets a new address
// and no browser keeps an old copy after a deploy.
const fingerprint = (file) => createHash('sha256').update(readFileSync(join(root, file))).digest('hex').slice(0, 10);
const versions = { '/styles.css': `/styles.css?v=${fingerprint('styles.css')}`, '/script.js': `/script.js?v=${fingerprint('script.js')}` };
// Images too, so a new logo or tab icon shows at once instead of after the day-long cache.
for (const entry of readdirSync(join(root, 'img'), { recursive: true, withFileTypes: true })) {
  if (!entry.isFile() || entry.name.startsWith('.')) continue;
  const file = relative(root, join(entry.parentPath, entry.name));
  versions[`/${file}`] = `/${file}?v=${fingerprint(file)}`;
}
// WhatsApp and others need the whole address of the preview picture, not a path.
const site = 'https://myqalbapp.com';
const escape = (s) => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');

// {{mark:name}} is the logo in pieces, so it can be written: the letters, the dots and the gold stroke. The shapes come from
// the logo file, so a new logo changes this too. The two `data-pen` lines follow the middle of the strokes, by hand.
const [word, curve] = [...readFileSync(join(root, 'img/nikah-mark-gold.svg'), 'utf8').matchAll(/ d="([^"]+)"/g)].map((m) => m[1]);
const pieces = word.split('Z').filter(Boolean).map((p) => `${p}Z`);
if (!curve || pieces.length !== 5) throw new Error('The logo has other pieces now: see {{mark:}} in build.mjs');
const letters = pieces[0] + pieces[4];
const markSvg = (name) => `<svg class="mark" data-mark viewBox="0 0 622 491" aria-hidden="true">
  <defs>
    <linearGradient id="gold-${name}" gradientUnits="userSpaceOnUse" x1="330" y1="20" x2="560" y2="470"><stop offset="0" stop-color="#FCE3AE"/><stop offset=".5" stop-color="#F7CB73"/><stop offset="1" stop-color="#E3AC45"/></linearGradient>
    <mask id="word-${name}" maskUnits="userSpaceOnUse" x="-40" y="-40" width="700" height="570"><path data-pen pathLength="1" d="M486 262C452 246 470 190 505 190C548 194 556 262 520 296C492 322 452 322 440 292C430 250 428 180 434 96C434 190 440 262 424 306C408 346 372 346 362 312C360 296 362 284 364 262C362 300 318 340 262 366C190 398 112 384 62 320C14 250 22 166 88 116C156 72 240 92 272 152C282 172 286 186 290 212" fill="none" stroke="#fff" stroke-width="88" stroke-linejoin="round"/></mask>
    <mask id="curve-${name}" maskUnits="userSpaceOnUse" x="-40" y="-40" width="700" height="570"><path data-pen pathLength="1" d="M288 204C296 150 330 96 384 62C450 24 524 30 560 90C600 160 566 262 510 318C456 370 384 402 324 480" fill="none" stroke="#fff" stroke-width="76" stroke-linejoin="round"/></mask>
  </defs>
  <g class="strokes"><g mask="url(#word-${name})"><path d="${letters}" fill="#fff" fill-rule="evenodd"/></g><g mask="url(#curve-${name})"><path d="${curve}" fill="url(#gold-${name})"/></g></g>
  <g class="mark-dots" fill="#fff">${pieces.slice(1, 4).map((d) => `<path d="${d}"/>`).join('')}</g>
  <g class="whole"><path d="${letters}" fill="#fff" fill-rule="evenodd"/><path d="${curve}" fill="url(#gold-${name})"/></g>
  <circle class="nib" r="9" fill="#FFF3D2"/>
</svg>`;

rmSync(dist, { recursive: true, force: true });
mkdirSync(dist, { recursive: true });

const pages = readdirSync(join(root, 'src/pages')).filter((f) => f.endsWith('.html'));
for (const file of pages) {
  const source = readFileSync(join(root, 'src/pages', file), 'utf8');
  // The first line names the page: <!-- page: x | title: y | description: z -->
  const head = /^<!--\s*(.*?)\s*-->\n/.exec(source);
  if (!head) throw new Error(`${file}: the first line must describe the page`);
  const meta = Object.fromEntries(head[1].split(' | ').map((part) => {
    const at = part.indexOf(':');
    return [part.slice(0, at).trim(), part.slice(at + 1).trim()];
  }));
  for (const key of ['page', 'title', 'description']) {
    if (!meta[key]) throw new Error(`${file}: missing ${key}`);
  }
  const html = layout
    .replace(/\{\{current:([a-z-]+)\}\}/g, (_, name) => (name === meta.page ? ' aria-current="page"' : ''))
    .replaceAll('{{title}}', escape(meta.title))
    .replaceAll('{{description}}', escape(meta.description))
    .replaceAll('{{page}}', meta.page)
    .replace('{{content}}', () => source.slice(head[0].length))
    .replace(/\{\{mark:([a-z]+)\}\}/g, (_, name) => markSvg(name));
  if (/\{\{[^}]+\}\}/.test(html)) throw new Error(`${file}: a placeholder was left unfilled`);
  const stamped = html.replace(/(href|src|content)="(\/styles\.css|\/script\.js|\/img\/[^"?]+)"/g, (all, attr, url) => {
    if (!versions[url]) throw new Error(`${file}: ${url} does not exist`);
    return `${attr}="${attr === 'content' ? site : ''}${versions[url]}"`;
  });
  writeFileSync(join(dist, file), stamped);
}

for (const asset of ['styles.css', 'script.js', 'fonts', 'img']) {
  cpSync(join(root, asset), join(dist, asset), { recursive: true });
}
console.log(`landing: built ${pages.length} pages into landing/dist`);
