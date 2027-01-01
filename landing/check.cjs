// Checks every landing page in headless Chrome, at desktop and phone size: one h1, the header
// marks the current page, the download section is there, and there are no errors, failed
// requests or sideways scrolling. Also drives the phone at the top of the home page, the story,
// the forwarded biodata, "both yes", the logo that is written, the scroll story on /app, the phone
// menu, and where a refresh goes.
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
      await p.goto(BASE + path, { waitUntil: 'networkidle' }); await p.waitForTimeout(path === '/' ? 4600 : 1200);
      const info = await p.evaluate(() => ({
        h1: document.querySelectorAll('h1').length,
        current: document.querySelector('#nav [aria-current="page"]')?.textContent || '(none)',
        download: !!document.querySelector('#download .store-badge') && !!document.querySelector('#download a[href^="mailto:"]'),
        over: document.documentElement.scrollWidth - innerWidth,
        title: document.title,
      }));
      out.push(`${label} ${path.padEnd(14)} h1=${info.h1} current=${info.current.padEnd(15)} download=${info.download} overflow=${info.over} errors=${errs.length} failed=${bad.length} ${bad.join(' ')} | ${info.title}`);
      await p.screenshot({ path: `${OUT}/${label}${path.replace(/\//g, '_') || '_home'}.png` });
      if (path === '/') {
        // Everything that moves must end up in its place: the logo, the phone, the biodata, and the last phone.
        const shown = (sel) => p.evaluate((s) => { let o = 1; for (let e = document.querySelector(s); e; e = e.parentElement) o *= +getComputedStyle(e).opacity; return o > 0.95; }, sel);
        const moved = [];
        for (const sel of ['.hero-mark .whole', '.hero-phone .phone']) if (!await shown(sel)) moved.push(sel);
        const sheets = (edge) => p.evaluate((e) => { const pinned = innerWidth > 920, r = document.querySelector(pinned ? '[data-leak]' : '.sheets').getBoundingClientRect(); scrollTo({ top: scrollY + (e === 'end' ? (pinned ? r.bottom - innerHeight : r.top - 20) : r.top - (pinned ? 0 : innerHeight * 0.85)), behavior: 'instant' }); }, edge);
        await sheets('start'); await p.waitForTimeout(250); if (!await shown('.sheet-1')) moved.push('.sheet-1');
        await sheets('end'); await p.waitForTimeout(250); if (!await shown('.safe .phone')) moved.push('.safe .phone');
        await p.evaluate(() => document.querySelector('.band-end').scrollIntoView({ block: 'center', behavior: 'instant' })); await p.waitForTimeout(3200);
        for (const sel of ['.band-end .whole', '.band-end .phone']) if (!await shown(sel)) moved.push(sel);
        out.push(`  moving parts failed=${moved.length} ${moved.join(' ')}`);
        await p.evaluate(() => scrollTo({ top: 0, behavior: 'instant' })); await p.waitForTimeout(200);
        await p.click('[data-act="propose"]'); await p.waitForTimeout(150);
        out.push('  phone at the top says: ' + await p.textContent('[data-toast]') + ', ' + await p.textContent('[data-left]'));
        const yes = [];
        for (const who of ['sara', 'yusuf']) { await p.click(`[data-yes-by="${who}"]`); yes.push(await p.textContent('[data-yes-result]')); }
        out.push('  both yes: ' + yes.join(' | '));
        if (!/not changed/.test(yes[0]) || !/both said yes/.test(yes[1])) out.push('  both yes failed=1');
        await p.waitForTimeout(4200); await p.screenshot({ path: `${OUT}/${label}_both_yes.png` });
        const cut = await p.evaluate(() => [...document.images].filter((i) => i.complete && !i.naturalWidth).map((i) => i.src));
        out.push(`  pictures failed=${cut.length} ${cut.join(' ')}`);
      }
      if (label === 'desktop' && path === '/') {
        const seen = [];
        for (let i = 0; i < 6; i++) { await p.evaluate((n) => document.querySelector(`[data-tale-step="${n}"]`).scrollIntoView({ block: 'center', behavior: 'instant' }), i); await p.waitForTimeout(250); seen.push(await p.evaluate(() => document.querySelector('[data-tale-screens] .on').getAttribute('src').match(/app\/([a-z]+)/)[1])); }
        out.push('  story screens: ' + seen.join(','));
        if (new Set(seen).size !== 6) out.push('  story failed=1');
        await p.click('main a[href="/safety"]'); await p.waitForURL('**/safety');
        out.push('  link opens: ' + new URL(p.url()).pathname);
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
    // A refresh on a menu page opens the home page. The home page and the legal pages stay, and so does a normal visit.
    const r = await ctx.newPage();
    const wrong = [];
    for (const path of pages) {
      await r.goto(BASE + path, { waitUntil: 'load' }); await r.waitForTimeout(150);
      if (new URL(r.url()).pathname !== path) wrong.push(`${path} did not open`);
      await r.reload({ waitUntil: 'load' }).catch(() => {}); await r.waitForTimeout(400);
      const want = ['/app', '/how-it-works', '/family', '/safety', '/faq'].includes(path) ? '/' : path;
      if (new URL(r.url()).pathname !== want) wrong.push(`${path} went to ${new URL(r.url()).pathname}`);
    }
    out.push(`${label} refresh failed=${wrong.length} ${wrong.join(', ')}`);
    await r.close();
    await ctx.close();
  }
  console.log(out.join('\n'));
  const bad = out.filter((l) => / (errors|failed|overflow)=[1-9]|h1=[02-9]|download=false/.test(l));
  console.log(bad.length ? `\n${bad.length} problem(s)` : `\nAll ${pages.length * 2} page checks passed`);
  process.exitCode = bad.length ? 1 : 0;
  await b.close();
})().catch((e) => { console.error('STOPPED', e.message); process.exit(1); });
