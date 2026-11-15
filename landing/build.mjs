// Builds the landing site into landing/dist: each page in src/pages is placed
// inside src/layout.html, so the header, the download section and the footer
// live in one file. No dependencies. Run: node landing/build.mjs
import { cpSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const dist = join(root, 'dist');
const layout = readFileSync(join(root, 'src/layout.html'), 'utf8');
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
  writeFileSync(join(dist, file), html);
}

for (const asset of ['styles.css', 'script.js', 'fonts', 'img']) {
  cpSync(join(root, asset), join(dist, asset), { recursive: true });
}
console.log(`landing: built ${pages.length} pages into landing/dist`);
