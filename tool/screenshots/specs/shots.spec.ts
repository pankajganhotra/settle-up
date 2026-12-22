// Re-shoots the 390dp Home + add-expense screens. Run: SCHEME=dark|light npm run shots
import { test } from '@playwright/test';
import { seed, EMAIL, PASSWORD } from '../helpers/seed';

const SCHEME = process.env.SCHEME ?? 'dark';
const OUT = process.env.OUT ?? '../../docs/tvc-141';
const labelsOf = (page: any) => page.locator('flt-semantics').evaluateAll((els: HTMLElement[]) =>
  [...new Set(els.map((e) => e.getAttribute('aria-label') || e.innerText).filter(Boolean))]);

test(`shots ${SCHEME}`, async ({ page }) => {
  await seed();
  await page.goto('/');
  await page.addStyleTag({ content: '.firebase-emulator-warning{display:none!important}' });
  const ph = page.locator('flt-semantics-placeholder');
  await ph.waitFor({ state: 'attached', timeout: 60_000 });
  await page.waitForTimeout(2500);
  await ph.dispatchEvent('click');
  await page.waitForTimeout(1500);
  for (let i = 0; i < 3; i++) {
    await page.getByRole('textbox', { name: 'Email' }).click();
    await page.keyboard.type(EMAIL, { delay: 20 });
    await page.keyboard.press('Tab');
    await page.keyboard.type(PASSWORD, { delay: 20 });
    await page.getByRole('button', { name: 'Sign in' }).click();
    if (await page.getByRole('button', { name: 'Home' }).waitFor({ timeout: 15_000 }).then(() => true, () => false)) break;
    await page.reload();
    await ph.waitFor({ state: 'attached', timeout: 60_000 });
    await page.waitForTimeout(2500);
    await ph.dispatchEvent('click');
    await page.waitForTimeout(1500);
  }
  await page.getByRole('button', { name: 'Home' }).waitFor({ timeout: 30_000 });
  await page.waitForTimeout(2500);
  const shot = (n: string) => page.screenshot({ path: `${OUT}/after-${SCHEME}-${n}.png` });
  await shot('home');
  await page.getByRole('button', { name: 'Add expense' }).first().click();
  await page.waitForTimeout(1500);
  await shot('add1');
  await page.keyboard.type('4200');
  await page.getByRole('textbox', { name: /for\?/ }).fill('Dinner at Fisherman\'s Wharf');
  await page.mouse.click(213, 715); // Goa trip chip
  await page.getByRole('button', { name: 'Next', exact: true }).click();
  await page.waitForTimeout(1500);
  await shot('add2');
  console.log('STEP2', JSON.stringify(await labelsOf(page)));
  await page.getByRole('button', { name: 'Next', exact: true }).click();
  await page.waitForTimeout(1500);
  await shot('add3');
  console.log('STEP3', JSON.stringify(await labelsOf(page)));
});
