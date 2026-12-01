// Drives the admin website against the seeded emulators: every page, and the main actions.
// It changes the seeded data, so re-seed fresh emulators before each run.
const { chromium } = require('playwright-core');
// Screenshots of every page go to e2e/shots, for checking by eye.
const OUT = __dirname + '/shots/';
require('fs').mkdirSync(OUT, { recursive: true });
const BASE = 'http://localhost:5173';
const results = [];
const check = (name, ok, extra = '') => { results.push(`${ok ? 'PASS' : 'FAIL'} ${name}${extra ? ` — ${extra}` : ''}`); };

(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('dialog', (d) => d.accept());
  const shot = (n) => page.screenshot({ path: OUT + n + '.png', fullPage: true });
  const settle = () => page.waitForLoadState('networkidle').catch(() => undefined);

  // Sign in as the owner, who is promoted to admin on first visit.
  await page.goto(BASE);
  await page.getByLabel('Test password').fill('test-pass-123');
  await shot('00-signin');
  await page.getByRole('button', { name: 'Sign in to emulators' }).click();
  await page.getByText('Needs a decision').waitFor({ timeout: 30000 });
  await settle();
  await shot('01-dashboard');
  check('owner becomes admin and sees admin nav', await page.getByRole('link', { name: 'Settings' }).isVisible());
  check('dashboard shows 2 profiles to review', (await page.locator('a.todo-card', { hasText: 'Profiles to review' }).innerText()).includes('2'));

  // Review queue: the scam profile carries flags.
  await page.getByRole('link', { name: /Profile reviews/ }).click();
  await page.getByRole('option', { name: /RIZWAN/ }).click();
  await settle();
  const flags = await page.getByLabel('Things to check').innerText();
  check('scam profile flagged for phone number', flags.includes('phone number'));
  check('scam profile flagged for money talk', flags.includes('money'));
  check('scam profile flagged as under 21', flags.includes('Young') || flags.includes('Under 18'), flags.split('\n')[0]);
  await shot('02-review-rizwan');
  await page.getByRole('button', { name: 'Ask for changes' }).click();
  await page.getByRole('button', { name: 'Please remove phone numbers, links and social handles from your text.' }).click();
  await page.getByRole('button', { name: 'Send back for changes' }).click();
  await page.getByText('Sent back for changes.').waitFor();
  check('ask for changes works', true);
  await page.getByRole('option', { name: /Sara Khan/ }).click();
  await shot('03-review-sara');
  await page.getByRole('button', { name: 'Approve' }).click();
  await page.getByText('Approved. The profile is live.').waitFor();
  await page.getByText('The queue is empty').waitFor();
  check('approve works and empties the queue', true);

  // Documents.
  await page.getByRole('link', { name: /Documents/ }).click();
  await page.getByRole('cell', { name: 'Ayesha Rahman' }).waitFor();
  await shot('04-documents');
  const row = page.getByRole('row', { name: /Ayesha Rahman/ });
  await row.getByRole('button', { name: 'Approve' }).click();
  await page.getByText('Document approved.').waitFor();
  check('document approve works', true);

  // Reports.
  await page.getByRole('link', { name: /Reports/ }).click();
  await page.getByText('He asked me to send money').waitFor();
  await shot('05-reports');
  const card = page.locator('article', { hasText: 'He asked me to send money' });
  await card.getByRole('button', { name: 'Uphold' }).click();
  await page.getByRole('button', { name: 'Uphold', exact: true }).last().click();
  await page.getByText('Report upheld.').waitFor();
  check('uphold report works', true);
  const ids = await page.locator('body').innerText();
  check('reporter ids never shown on reports page', !ids.includes('ayesha_farhan') && !ids.includes('x1_farhan'));

  // Fraud & risk.
  await page.getByRole('link', { name: 'Fraud & risk' }).click();
  await page.getByRole('cell', { name: /Farhan Malik/ }).waitFor();
  await settle();
  await shot('06-risk');
  const first = await page.locator('tbody tr').first().innerText();
  check('riskiest member listed first is Farhan', first.includes('Farhan'), first.replace(/\s+/g, ' ').slice(0, 80));

  // Member file and actions.
  await page.locator('tbody tr').first().click();
  await page.getByRole('heading', { name: 'Farhan Malik' }).waitFor();
  await settle();
  await shot('07-member-farhan');
  await page.getByRole('button', { name: 'Suspend' }).click();
  await page.getByRole('button', { name: 'Asked members for money' }).click();
  await page.getByRole('button', { name: 'Suspend', exact: true }).last().click();
  await page.getByText('Member suspended.').waitFor();
  await page.getByRole('button', { name: 'Lift suspension' }).waitFor();
  check('suspend works', true);
  const body = await page.locator('body').innerText();
  check('member file shows no message text or reporter', !body.includes('ayesha_farhan'));

  // Every member, newest first, a page at a time; a row opens the member file.
  await page.getByRole('link', { name: 'Members' }).click();
  await page.getByRole('navigation', { name: 'Pages' }).waitFor();
  const pager = await page.getByRole('navigation', { name: 'Pages' }).innerText();
  check('members page lists everyone with a page count', /of \d+ members/.test(pager) && pager.includes('Page 1 of 1'), pager.replace(/\s+/g, ' '));
  check('list rows match the count', (await page.locator('tbody tr').count()) === Number(pager.match(/of (\d+) members/)[1]));
  await page.getByLabel('Members per page').selectOption('50');
  await page.waitForURL(/size=50/);
  check('page size goes in the address', page.url().includes('size=50'));
  await shot('07b-members-list');
  await page.locator('tbody tr', { hasText: 'Farhan Malik' }).click();
  await page.getByRole('heading', { name: 'Farhan Malik' }).waitFor();
  check('a row in the list opens the member file', true);

  // Search, then grant credits.
  await page.getByRole('link', { name: 'Members' }).click();
  await page.getByLabel('Search members').fill('Imran');
  await page.getByRole('button', { name: 'Search' }).click();
  await page.getByRole('heading', { name: 'Imran Qureshi' }).waitFor();
  check('name search opens the single match', true);
  await page.getByLabel('Credits (±)').fill('2');
  await page.getByRole('button', { name: 'Give', exact: true }).click();
  await page.getByRole('button', { name: 'Goodwill after a problem' }).click();
  await page.getByRole('button', { name: 'Give', exact: true }).last().click();
  await page.getByText('Done.').waitFor();
  await page.locator('dd', { hasText: /^5$/ }).first().waitFor({ timeout: 10000 }).catch(() => undefined);
  await settle();
  const credits = await page.locator('dd', { hasText: /^5$/ }).count();
  check('grant adds credits (3 → 5)', credits > 0);
  await shot('08-member-imran');

  // Payments, team, settings, audit.
  await page.getByRole('link', { name: 'Payments' }).click();
  await page.getByRole('cell', { name: /nikah_monthly/ }).waitFor();
  await shot('09-payments');
  check('payments listed', true);

  await page.getByRole('link', { name: 'Team' }).click();
  await page.getByRole('cell', { name: 'reviewer@nikah.test' }).waitFor();
  await page.getByLabel('Their Google email').fill('ayesha@example.com');
  await page.getByRole('button', { name: 'Add' }).click();
  await page.getByRole('cell', { name: 'ayesha@example.com' }).waitFor();
  check('add a reviewer by email', true);
  await shot('10-team');

  await page.getByRole('link', { name: 'Settings' }).click();
  await page.getByLabel('Proposals per day').waitFor();
  await page.getByLabel('Proposals per day').fill('7');
  await page.getByRole('button', { name: /Save 1 change/ }).click();
  await page.getByText('Settings saved.').waitFor();
  check('change a setting', true);
  await shot('11-settings');

  await page.getByRole('link', { name: 'Audit log' }).click();
  await page.getByRole('cell', { name: 'limits changed' }).waitFor({ timeout: 60000 }).catch(async () => { await shot('fail-audit'); throw new Error('audit page'); });
  await shot('12-audit');
  const audit = await page.locator('tbody').innerText();
  for (const a of ['profile approve', 'profile changes', 'document approve', 'report uphold', 'member suspended', 'member granted', 'role reviewer', 'limits changed']) {
    check(`audit has "${a}"`, audit.includes(a));
  }

  // A reviewer cannot see admin pages.
  await page.getByRole('button', { name: 'Sign out' }).click();
  await page.getByRole('button', { name: 'Sign in to emulators' }).waitFor();
  await page.getByLabel('Test email').fill('reviewer@nikah.test');
  await page.getByLabel('Test password').fill('test-pass-123');
  await page.getByRole('button', { name: 'Sign in to emulators' }).click();
  // Signed out on the audit page, so the reviewer lands there and must be turned away.
  await page.getByText('Admins only.').waitFor();
  check('reviewer landing on an admin page is turned away', true);
  check('reviewer has no Settings link', !(await page.getByRole('link', { name: 'Settings' }).isVisible()));
  await page.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByText('Needs a decision').waitFor();
  check('reviewer sees the dashboard', true);
  await shot('14-reviewer');

  // Phone width and dark mode.
  const phone = await browser.newContext({ viewport: { width: 390, height: 844 }, colorScheme: 'dark' });
  const p2 = await phone.newPage();
  await p2.goto(BASE);
  await p2.getByLabel('Test password').fill('test-pass-123');
  await p2.getByRole('button', { name: 'Sign in to emulators' }).click();
  await p2.getByText('Needs a decision').waitFor();
  await p2.waitForLoadState('networkidle').catch(() => undefined);
  await p2.screenshot({ path: OUT + '13-phone-dark.png', fullPage: false });
  const overflow = await p2.evaluate(() => document.documentElement.scrollWidth > window.innerWidth + 1);
  check('no sideways scroll at phone width', !overflow);

  check('no console errors', errors.length === 0, errors.slice(0, 3).join(' | '));
  console.log(results.join('\n'));
  await browser.close();
})().catch((e) => { console.log(results.join('\n')); console.error('STOPPED:', e.message.split('\n')[0]); process.exit(1); });
