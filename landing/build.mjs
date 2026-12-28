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
const site = 'https://nikah-landing.web.app';
const escape = (s) => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');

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
    .replace('{{content}}', source.slice(head[0].length));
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
