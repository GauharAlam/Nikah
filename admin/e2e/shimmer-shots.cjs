// Screenshots of each page's shimmer placeholder: server answers are held back
// for a few seconds so the placeholder stays on screen. Run against seeded emulators.
const { chromium } = require('playwright-core');
const OUT = process.argv[2] || __dirname + '/shots/shimmer/';
require('fs').mkdirSync(OUT, { recursive: true });
const BASE = 'http://localhost:5173';

(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(BASE);
  await page.getByLabel('Email').fill('owner@nikah.test');
  await page.getByLabel('Password', { exact: true }).fill('test-pass-123');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await page.getByText('Needs a decision').waitFor({ timeout: 30000 });

  // From here on, every call to the functions waits 4 seconds.
  let hold = true;
  await page.route(/127\.0\.0\.1:5001|localhost:5001/, async (route) => {
    if (hold) await new Promise((r) => setTimeout(r, 4000));
    await route.continue().catch(() => undefined);
  });
  // A fresh load: first the access check, then the dashboard waiting for its numbers.
  await page.goto(BASE + '/');
  await page.waitForTimeout(700);
  console.log(`access check: ${await page.locator('.sk').count()} shimmer blocks`);
  await page.screenshot({ path: OUT + '00-access-check.png' });
  await page.waitForSelector('.placeholder .sk', { timeout: 10000 });
  await page.waitForTimeout(300);
  console.log(`dashboard: ${await page.locator('.sk').count()} shimmer blocks`);
  await page.screenshot({ path: OUT + '01-dashboard.png' });
  await page.getByText('Needs a decision').waitFor({ timeout: 15000 });

  // Other pages, opened inside the app as a click would.
  const pages = [
    ['02-review', '/review'], ['03-documents', '/documents'], ['04-reports', '/reports'], ['05-risk', '/risk'],
    ['06-payments', '/payments'], ['07-audit', '/audit'], ['08-team', '/team'], ['09-settings', '/settings'],
    ['10-member', '/members/farhan'],
  ];
  for (const [name, path] of pages) {
    await page.evaluate((p) => { history.pushState({}, '', p); dispatchEvent(new PopStateEvent('popstate')); }, path);
    await page.waitForTimeout(800);
    const shown = await page.locator('.sk').count();
    const text = await page.getByText(/Loading…|Checking your access|Opening member file|Scoring members/).count();
    console.log(`${name}: ${shown} shimmer blocks, loading text ${text}`);
    await page.screenshot({ path: OUT + name + '.png' });
    await page.waitForTimeout(3800);
  }
  hold = false;
  console.log(errors.length ? 'page errors: ' + errors.join(' | ') : 'no page errors');
  await browser.close();
})();
