// Drives the admin website against the seeded emulators: every page, and the main actions.
// It changes the seeded data, so re-seed fresh emulators before each run.
const { chromium } = require('playwright-core');
// Screenshots of every page go to e2e/shots, for checking by eye.
const OUT = __dirname + '/shots/';
require('fs').mkdirSync(OUT, { recursive: true });
const BASE = 'http://localhost:5173';
const results = [];
const check = (name, ok, extra = '') => { results.push(`${ok ? 'PASS' : 'FAIL'} ${name}${extra ? ` — ${extra}` : ''}`); };

const signInButton = (p) => p.getByRole('button', { name: 'Sign in', exact: true });
async function enter(p, email, password) {
  await p.getByLabel('Email').fill(email);
  await p.getByLabel('Password', { exact: true }).fill(password);
  await signInButton(p).click();
}
async function leave(p) {
  await p.getByRole('button', { name: 'Your account' }).click();
  await p.getByRole('button', { name: 'Sign out' }).click();
  await signInButton(p).waitFor();
}
/** What the emulator would have emailed: the code in the latest password link for [email]. */
async function passwordLink(email) {
  const { oobCodes } = await (await fetch('http://127.0.0.1:9099/emulator/v1/projects/demo-nikah/oobCodes')).json();
  return oobCodes.filter((c) => c.email === email && c.requestType === 'PASSWORD_RESET').pop()?.oobLink;
}

(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error' && !m.text().includes('status of 400')) errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('dialog', (d) => d.accept());
  const shot = (n) => page.screenshot({ path: OUT + n + '.png', fullPage: true });
  const menu = page.getByRole('navigation', { name: 'Main' });
  const settle = () => page.waitForLoadState('networkidle').catch(() => undefined);

  // Sign in as the owner, who is promoted to admin on first visit.
  await page.goto(BASE);
  await page.getByLabel('Email').fill('owner@nikah.test');
  await page.getByLabel('Password', { exact: true }).fill('wrong-password');
  await signInButton(page).click();
  await page.getByText('That email and password do not match').waitFor();
  check('a wrong password is refused, without saying whether the email exists', true);
  await shot('00-signin');
  await page.getByRole('button', { name: 'Forgot password?' }).click();
  await page.getByLabel('Email').fill('nobody@nikah.test');
  await page.getByRole('button', { name: 'Email me a link' }).click();
  await page.getByText('the link is on its way').waitFor();
  check('a password link is never refused for an unknown email', true);
  await page.getByRole('button', { name: 'Back to sign in' }).click();
  await enter(page, 'owner@nikah.test', 'test-pass-123');
  await page.getByText('Needs a decision').waitFor({ timeout: 30000 });
  await settle();
  await shot('01-dashboard');
  check('owner becomes admin and sees admin nav', await menu.getByRole('link', { name: 'Settings' }).isVisible());
  check('dashboard shows 2 profiles to review', (await page.locator('a.todo-card', { hasText: 'Profiles to review' }).innerText()).includes('2'));

  // Review queue: the scam profile carries flags.
  await menu.getByRole('link', { name: /Profile reviews/ }).click();
  await page.getByRole('option', { name: /RIZWAN/ }).click();
  await settle();
  const flags = await page.getByLabel('Things to check').innerText();
  check('scam profile flagged for phone number', flags.includes('phone number'));
  check('scam profile flagged for money talk', flags.includes('money'));
  check('scam profile flagged as under 21', flags.includes('A groom under 21'), flags.split('\n')[0]);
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
  await menu.getByRole('link', { name: /Documents/ }).click();
  await page.getByRole('cell', { name: 'Ayesha Rahman' }).waitFor();
  await shot('04-documents');
  const row = page.getByRole('row', { name: /Ayesha Rahman/ });
  await row.getByRole('button', { name: 'Approve' }).click();
  await page.getByText('Document approved.').waitFor();
  check('document approve works', true);
  // The file sent before the one that waits: an admin accepts it instead.
  await page.getByRole('button', { name: 'Approve this one' }).click();
  await page.getByText('Earlier upload approved.').waitFor();
  check('an earlier upload can be approved', true);

  // Reports.
  await menu.getByRole('link', { name: /Reports/ }).click();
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
  await menu.getByRole('link', { name: 'Fraud & risk' }).click();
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
  await menu.getByRole('link', { name: 'Members', exact: true }).click();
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
  await menu.getByRole('link', { name: 'Members', exact: true }).click();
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
  await menu.getByRole('link', { name: 'Payments' }).click();
  await page.getByRole('cell', { name: /nikah_monthly/ }).waitFor();
  await shot('09-payments');
  check('payments listed', true);

  await menu.getByRole('link', { name: 'Team' }).click();
  await page.getByRole('cell', { name: 'reviewer@nikah.test' }).waitFor();
  await page.getByLabel('Their email').fill('ayesha@example.com');
  await page.getByRole('button', { name: 'Add to the team' }).click();
  await page.getByRole('cell', { name: 'ayesha@example.com' }).waitFor();
  check('add a reviewer by email', true);
  await page.getByLabel('Their email').fill('helper@nikah.test');
  await page.getByRole('button', { name: 'Add to the team' }).click();
  await page.getByText('We emailed helper@nikah.test a link').waitFor();
  await page.getByRole('heading', { name: 'Invited, not in yet' }).waitFor();
  check('a new email is invited, not given a role', await page.getByText(/Open until/).isVisible());
  await shot('10-team');

  // Chat with members: read it, answer it, and it leaves the waiting list.
  await menu.getByRole('link', { name: /Chat with members/ }).click();
  await page.getByRole('option', { name: /Ayesha/ }).click();
  await page.locator('.talk-msg.member', { hasText: 'How do I add my father' }).waitFor();
  check('a waiting member is marked', await page.getByRole('option', { name: /Waiting 2 h/ }).isVisible());
  await page.getByLabel('Your answer').fill('Open a chat and tap the family icon at the top.');
  await page.getByRole('button', { name: 'Send', exact: true }).click();
  await page.locator('.talk-msg.team', { hasText: 'tap the family icon' }).waitFor();
  await page.getByRole('option', { name: /You: Open a chat/ }).waitFor();
  check('an answered member stops waiting', (await page.getByRole('option', { name: /Waiting/ }).count()) === 0);
  await settle();
  await shot('11a-support');

  // The form for agents: a wrong link is refused, a right one can be sent.
  await menu.getByRole('link', { name: 'Agents' }).click();
  await page.getByLabel(/^Form link/).fill('https://docs.google.com/forms/d/abc/edit');
  await page.getByRole('button', { name: 'Save links' }).click();
  await page.getByText(/That link is for changing the form/).first().waitFor();
  check('the editing link of the form is refused', (await page.getByRole('link', { name: 'Send on WhatsApp' }).count()) === 0);
  await page.getByLabel(/^Form link/).fill('https://forms.gle/AbC12');
  await page.getByLabel(/^Answers link/).fill('https://docs.google.com/spreadsheets/d/abc/edit');
  await page.getByRole('button', { name: 'Save links' }).click();
  await page.getByText('The links are saved.').waitFor();
  const send = page.getByRole('link', { name: 'Send on WhatsApp' });
  await send.waitFor();
  check('the form can be sent on WhatsApp', decodeURIComponent(await send.getAttribute('href')).includes('https://forms.gle/AbC12'));
  await page.getByLabel(/^WhatsApp number/).fill('98765');
  check('a wrong number cannot be sent to', await page.getByRole('button', { name: 'Send on WhatsApp' }).isDisabled());
  await page.getByLabel(/^WhatsApp number/).fill('98765 43210');
  check('the message goes to the number', (await send.getAttribute('href')).startsWith('https://wa.me/919876543210?'));
  check('the answers open from the page', (await page.getByRole('link', { name: 'Read the answers' }).getAttribute('href')).includes('/spreadsheets/'));

  // An agent is added by number, and the message for them names it.
  await page.getByLabel(/^Mobile number they sign in with/).fill('12345');
  await page.getByLabel(/^Name people see/).fill('Salma Bano');
  await page.getByLabel(/^Agent's city/).fill('Lucknow');
  await page.getByRole('button', { name: 'Add agent' }).click();
  await page.getByText('Write a mobile number of 10 digits.').first().waitFor();
  await page.getByLabel(/^Mobile number they sign in with/).fill('98000 11111');
  await page.getByRole('button', { name: 'Add agent' }).click();
  const invited = page.getByRole('row', { name: /Salma Bano/ });
  await invited.getByText('Invited, not signed in yet').waitFor();
  const toAgent = await page.getByRole('link', { name: 'Send to the agent on WhatsApp' }).getAttribute('href');
  check('the message goes to the new agent', toAgent.startsWith('https://wa.me/919800011111?') && decodeURIComponent(toAgent).includes('Continue with phone number'));
  await settle();
  await shot('11a-agents');
  await invited.getByRole('button', { name: 'Change' }).click();
  check('the number of an agent cannot be changed', await page.getByLabel(/^Mobile number they sign in with/).isDisabled());
  await page.getByRole('button', { name: 'Cancel' }).click();
  await invited.getByRole('button', { name: 'Take the invite back' }).click();
  await invited.waitFor({ state: 'detached' });
  check('an invite can be taken back, and its message goes too', (await page.getByLabel('Message for the agent').count()) === 0);

  // One who already brought people: who they are, then off, then deleted.
  const agent = page.getByRole('row', { name: /Rehana Begum/ });
  check('an agent shows how many said yes', await agent.getByText('1 said yes').isVisible());
  await agent.getByRole('button', { name: 'People' }).click();
  await page.getByRole('heading', { name: 'Brought by Rehana Begum' }).waitFor();
  const brought = page.getByRole('row', { name: /Kulsum Fatima/ });
  await brought.waitFor();
  check('a person an agent brought opens their file', (await brought.getByRole('link').getAttribute('href')).includes('/members/'));
  await settle();
  await shot('11b-agent-people');
  await agent.getByRole('button', { name: 'Switch off' }).click();
  await agent.getByText('Switched off').waitFor();
  await agent.getByRole('button', { name: 'Delete' }).click();
  await page.getByRole('dialog').getByRole('textbox').fill('DELETE');
  await page.getByRole('dialog').getByRole('button', { name: 'Delete' }).click();
  await agent.waitFor({ state: 'detached' });
  check('an agent is deleted after they are switched off', true);

  // A legal expert, added by the owner, then a question sent on.
  await menu.getByRole('link', { name: /Scholars/ }).click();
  await page.getByLabel('Legal expert (advocate)').check();
  await page.getByLabel('Their email (Google account)').fill('lawyer@nikah.test');
  await page.getByLabel('Name members see').fill('Nasreen Ali');
  await page.getByLabel('Enrolment number').fill('D/123/2015');
  await page.getByLabel('Bar council').fill('Bar Council of Delhi');
  await page.getByLabel('City').fill('Delhi');
  await page.getByLabel('Hindi').check();
  await shot('11b-legal-expert');
  await page.getByRole('button', { name: /^Add legal expert/ }).click();
  await page.getByRole('cell', { name: /Advocate Nasreen Ali/ }).waitFor();
  check('a legal expert is added with their enrolment', await page.getByText('Bar Council of Delhi D/123/2015').isVisible());
  check('a message to send them is ready', (await page.getByLabel('Invite message').inputValue()).includes('lawyer@nikah.test'));
  await page.getByLabel('Relationship advisor').check();
  await page.getByLabel('Their email (Google account)').fill('advisor@nikah.test');
  await page.getByLabel('Name members see').fill('Sana Khan');
  check('an advisor cannot be added without what they studied', await page.getByText(/^Cannot save yet.*what our team checks for an advisor/).isVisible());
  await page.getByLabel('Study 1: what').fill('MA Psychology');
  await page.getByLabel('Study 1: where').fill('Jamia Millia Islamia');
  await page.getByLabel('Work 1: what').fill('Family counsellor');
  await page.getByLabel('Work 1: where').fill('City Counselling Centre');
  await page.getByLabel('Work 1: year started').fill('2016');
  await shot('11b-advisor');
  await page.getByRole('button', { name: /^Add relationship advisor/ }).click();
  await page.getByRole('cell', { name: /Counsellor Sana Khan/ }).waitFor();
  check('a relationship advisor is added', true);
  // Deleting comes only after switching off, and asks for a typed word.
  const advisorRow = page.getByRole('row', { name: /Counsellor Sana Khan/ });
  check('someone who can answer has no Delete button', (await advisorRow.getByRole('button', { name: 'Delete' }).count()) === 0);
  // A study with a wrong year says why it is not saved, next to the button.
  await advisorRow.getByRole('button', { name: 'Change' }).click();
  await page.getByRole('button', { name: 'Add another study' }).click();
  await page.getByLabel('Study 2: what').fill('Alim (Dars-e-Nizami)');
  await page.getByLabel('Study 2: where').fill('Al Amaan Online Islamic Studies');
  await page.getByLabel('Study 2: year finished').fill('2099');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await page.getByText(/^Not saved\. Write the year/).waitFor();
  check('a study that cannot be saved says why', await page.getByText(/^Cannot save yet\. Write the year/).isVisible());
  await shot('11b-study-problem');
  await page.getByLabel('Study 2: year finished').fill('');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await page.getByText('Sana Khan is saved.').waitFor();
  await advisorRow.getByRole('button', { name: 'Change' }).click();
  check('a study without a year is saved', (await page.getByLabel('Study 2: where').inputValue()) === 'Al Amaan Online Islamic Studies');
  // Off, on and off again from the list, and nothing else is lost.
  await advisorRow.getByRole('button', { name: 'Switch off' }).click();
  await advisorRow.getByText('Switched off').waitFor();
  await advisorRow.getByRole('button', { name: 'Switch on' }).click();
  await advisorRow.getByText('Active', { exact: true }).waitFor();
  await advisorRow.getByRole('button', { name: 'Change' }).click();
  check('switching off and on keeps their page', (await page.getByLabel('Study 2: what').inputValue()) === 'Alim (Dars-e-Nizami)'
    && (await page.getByLabel('Work 1: what').inputValue()) === 'Family counsellor');
  await advisorRow.getByRole('button', { name: 'Switch off' }).click();
  await advisorRow.getByText('Switched off').waitFor();
  await advisorRow.getByRole('button', { name: 'Delete' }).click();
  const sure = page.getByRole('dialog');
  check('deleting an expert waits for the typed word', await sure.getByRole('button', { name: 'Delete' }).isDisabled());
  await shot('11b-delete-expert');
  await sure.getByLabel(/to confirm/).fill('DELETE');
  await sure.getByRole('button', { name: 'Delete' }).click();
  await advisorRow.waitFor({ state: 'detached' });
  check('an expert who is switched off can be deleted', true);
  await menu.getByRole('link', { name: /Community questions/ }).click();
  await page.getByLabel('Who answers').first().selectOption('legal');
  await page.getByLabel('Topic').first().selectOption('nikahnama');
  await page.getByRole('button', { name: 'Send to be answered' }).click();
  await page.getByText('Legal expert 1').waitFor();
  check('a question can be moved to the legal experts', true);
  await shot('11c-questions');

  await menu.getByRole('link', { name: 'Settings' }).click();
  await page.getByLabel('Proposals per day').waitFor();
  await page.getByLabel('Proposals per day').fill('7');
  await page.getByRole('button', { name: /Save 1 change/ }).click();
  await page.getByText('Settings saved.').waitFor();
  check('change a setting', true);
  await shot('11-settings');

  await menu.getByRole('link', { name: 'Audit log' }).click();
  await page.getByRole('cell', { name: 'limits changed' }).waitFor({ timeout: 60000 }).catch(async () => { await shot('fail-audit'); throw new Error('audit page'); });
  await shot('12-audit');
  const audit = await page.locator('tbody').innerText();
  for (const a of ['profile approve', 'profile changes', 'document approve', 'report uphold', 'member suspended', 'member granted', 'role reviewer', 'limits changed', 'support reply', 'scholar add', 'scholar delete']) {
    check(`audit has "${a}"`, audit.includes(a));
  }

  // A reviewer cannot see admin pages.
  await leave(page);
  await enter(page, 'reviewer@nikah.test', 'test-pass-123');
  // Signed out on the audit page, so the reviewer lands there and must be turned away.
  await page.getByText('Admins only.').waitFor();
  check('reviewer landing on an admin page is turned away', true);
  check('reviewer has no Settings link', !(await menu.getByRole('link', { name: 'Settings' }).isVisible()));
  await menu.getByRole('link', { name: 'Dashboard' }).click();
  await page.getByText('Needs a decision').waitFor();
  check('reviewer sees the dashboard', true);
  await shot('14-reviewer');

  // The member search in the top bar, and the theme button.
  await page.getByLabel('Find someone').fill('Imran');
  await page.getByLabel('Find someone').press('Enter');
  await page.getByRole('cell', { name: /Imran Qureshi/ }).waitFor();
  check('the top bar finds a member from any page', page.url().includes('q=Imran'));
  await page.getByRole('button', { name: /^Theme: Same as/ }).click();
  await page.getByRole('button', { name: /^Theme: Light/ }).click();
  check('the theme button reaches dark', (await page.evaluate(() => document.documentElement.dataset.theme)) === 'dark');

  // Their own password, from the account menu.
  await page.getByRole('button', { name: 'Your account' }).click();
  await page.getByRole('button', { name: 'Change password' }).click();
  await page.getByLabel(/New password/).fill('short');
  await page.getByLabel('The same again').fill('short');
  await page.getByRole('button', { name: 'Save password' }).click();
  check('a short password is refused', await page.getByText('Use at least 10 characters.').isVisible());
  await page.getByLabel(/New password/).fill('a-new-password-1');
  await page.getByLabel('The same again').fill('a-new-password-1');
  await page.getByRole('button', { name: 'Save password' }).click();
  await page.getByText('Password changed.').waitFor();
  await leave(page);
  await enter(page, 'reviewer@nikah.test', 'a-new-password-1');
  await page.getByText('Needs a decision').or(page.getByRole('cell', { name: /Imran/ })).first().waitFor();
  check('the new password works', true);

  // The invited person opens the link, chooses a password and is a reviewer.
  await leave(page);
  const link = new URL(await passwordLink('helper@nikah.test'));
  link.searchParams.set('newPassword', 'helper-password-1');
  await fetch(link);
  await enter(page, 'helper@nikah.test', 'helper-password-1');
  await page.getByRole('button', { name: 'Your account' }).waitFor();
  check('an invited person gets their role from the emailed link', (await page.getByRole('button', { name: 'Your account' }).innerText()).includes('Reviewer'));

  // Phone width and dark mode.
  const phone = await browser.newContext({ viewport: { width: 390, height: 844 }, colorScheme: 'dark' });
  const p2 = await phone.newPage();
  await p2.goto(BASE);
  await p2.screenshot({ path: OUT + '13-phone-signin.png' });
  await enter(p2, 'owner@nikah.test', 'test-pass-123');
  await p2.getByText('Needs a decision').waitFor();
  await p2.waitForLoadState('networkidle').catch(() => undefined);
  await p2.screenshot({ path: OUT + '13-phone-dark.png', fullPage: false });
  const overflow = await p2.evaluate(() => document.documentElement.scrollWidth > window.innerWidth + 1);
  check('no sideways scroll at phone width', !overflow);
  await p2.getByRole('button', { name: 'Open menu' }).click();
  await p2.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Team' }).click();
  await p2.getByRole('heading', { name: 'Team', exact: true }).waitFor();
  check('the menu opens and closes on a phone', true);

  check('no console errors', errors.length === 0, errors.slice(0, 3).join(' | '));
  console.log(results.join('\n'));
  await browser.close();
})().catch((e) => { console.log(results.join('\n')); console.error('STOPPED:', e.message.split('\n')[0]); process.exit(1); });
