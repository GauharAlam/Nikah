// Checks every landing page in headless Chrome, at desktop and phone size: one h1, the header
// marks the current page, the download section is there, and there are no errors, failed
// requests or sideways scrolling. Also drives the home demo, the scroll story and the phone menu.
//
// Usage: node landing/check.cjs [base URL, default the hosting emulator] [screenshot folder]
// Needs Google Chrome (or CHROME_PATH) and playwright-core, which admin/ already installs.
const path = require('path');
const { chromium } = require(path.join(__dirname, '../admin/node_modules/playwright-core'));
const BASE = process.argv[2] || 'http://127.0.0.1:5002';
const OUT = process.argv[3] || path.join(__dirname, 'check-shots');
require('fs').mkdirSync(OUT, { recursive: true });
const pages = ['/', '/app', '/how-it-works', '/family', '/safety', '/faq', '/privacy', '/terms', '/delete-account'];
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
  const out = [];
  for (const [label, vp] of [['desktop', { width: 1440, height: 900 }], ['phone', { width: 390, height: 844 }]]) {
    const ctx = await b.newContext({ viewport: vp });
    for (const path of pages) {
      const p = await ctx.newPage();
      const errs = [], bad = [];
      p.on('pageerror', (e) => errs.push(String(e))); p.on('console', (m) => m.type() === 'error' && errs.push(m.text()));
      p.on('response', (r) => r.status() >= 400 && bad.push(r.status() + ' ' + r.url()));
      await p.goto(BASE + path, { waitUntil: 'networkidle' }); await p.waitForTimeout(path === '/' ? 3400 : 1200);
      const info = await p.evaluate(() => ({
        h1: document.querySelectorAll('h1').length,
        current: document.querySelector('#nav [aria-current="page"]')?.textContent || '(none)',
        download: !!document.querySelector('#download .store-badge') && !!document.querySelector('#download a[href^="mailto:"]'),
        over: document.documentElement.scrollWidth - innerWidth,
        title: document.title,
      }));
      out.push(`${label} ${path.padEnd(14)} h1=${info.h1} current=${info.current.padEnd(15)} download=${info.download} overflow=${info.over} errors=${errs.length} failed=${bad.length} ${bad.join(' ')} | ${info.title}`);
      await p.screenshot({ path: `${OUT}/${label}${path.replace(/\//g, '_') || '_home'}.png` });
      if (label === 'desktop' && path === '/') {
        await p.click('[data-act="propose"]'); await p.waitForTimeout(150);
        out.push('  home demo toast: ' + await p.textContent('[data-toast]'));
        await p.click('a.explore-card[href="/safety"]'); await p.waitForURL('**/safety');
        out.push('  explore card opens: ' + new URL(p.url()).pathname);
      }
      if (label === 'desktop' && path === '/app') {
        const r = await p.evaluate(() => { const x = document.querySelector('[data-story]').getBoundingClientRect(); return { top: x.top + scrollY, h: x.height }; });
        const seen = [];
        for (let i = 0; i < 4; i++) { await p.evaluate((y) => scrollTo(0, y), r.top + (r.h - 900) * (i + 0.5) / 4); await p.waitForTimeout(700); seen.push(await p.evaluate(() => document.querySelector('.s-screen.on')?.dataset.screen)); }
        out.push('  app story screens: ' + seen.join(','));
        await p.screenshot({ path: `${OUT}/desktop_app_story.png` });
      }
      if (label === 'phone' && path === '/faq') {
        await p.click('.menu-btn'); await p.waitForTimeout(200);
        await p.screenshot({ path: `${OUT}/phone_menu.png` });
        await p.click('#nav a[href="/family"]'); await p.waitForURL('**/family');
        out.push('  phone menu navigates to: ' + new URL(p.url()).pathname);
      }
      await p.close();
    }
    await ctx.close();
  }
  console.log(out.join('\n'));
  const bad = out.filter((l) => / (errors|failed|overflow)=[1-9]|h1=[02-9]|download=false/.test(l));
  console.log(bad.length ? `\n${bad.length} problem(s)` : `\nAll ${pages.length * 2} page checks passed`);
  process.exitCode = bad.length ? 1 : 0;
  await b.close();
})().catch((e) => { console.error('STOPPED', e.message); process.exit(1); });
