import { expect, Page } from '@playwright/test';
import { latestSmsCode } from './emulator';

// Flutter web draws to canvas. Accessibility semantics must be switched on once
// per page load before any text or control is reachable by role or name.
export async function openApp(page: Page): Promise<void> {
  await page.goto('/', { waitUntil: 'load' });
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 60_000 });
  // Each click toggles semantics, so click once per attempt and wait for the
  // tree to fill in before considering another click.
  for (let attempt = 0; attempt < 5; attempt++) {
    await placeholder.dispatchEvent('click');
    const populated = await expect
      .poll(() => page.locator('flt-semantics').count(), { timeout: 5_000 })
      .toBeGreaterThan(0)
      .then(() => true)
      .catch(() => false);
    if (populated) break;
  }
  await expect(page.getByRole('textbox', { name: '415 555 0123' }).or(
    page.getByRole('button', { name: 'Home' }),
  )).toBeVisible({ timeout: 60_000 });
}

export function digitsOf(phone: string): string {
  return phone.replace(/\D/g, '');
}

export async function signInWithPhone(
  page: Page,
  localPhone: string,
  name?: string,
): Promise<void> {
  if (name) {
    await page.getByRole('textbox', { name: 'Your name (new users)' }).fill(name);
  }
  await page.getByRole('textbox', { name: '415 555 0123' }).fill(localPhone);
  await page.getByRole('button', { name: 'Send code' }).click();
  const code = await waitForSmsCode(`+1${digitsOf(localPhone)}`);
  await codeField(page).fill(code);
  await page.getByRole('button', { name: 'Verify' }).click();
  await expectSignedIn(page);
}

// The code step has exactly one textbox. Its accessible name follows the typed
// value, so look it up by role instead of by its hint.
export function codeField(page: Page) {
  return page.getByRole('textbox');
}

export async function expectSignedIn(page: Page): Promise<void> {
  await expect(page.getByRole('button', { name: 'Home' })).toBeVisible({
    timeout: 60_000,
  });
}

export async function waitForSmsCode(phoneNumber: string): Promise<string> {
  const deadline = Date.now() + 20_000;
  let lastError: unknown;
  while (Date.now() < deadline) {
    try {
      return await latestSmsCode(phoneNumber);
    } catch (e) {
      lastError = e;
      await new Promise((r) => setTimeout(r, 500));
    }
  }
  throw lastError;
}

export async function goTab(page: Page, tab: 'Home' | 'Groups' | 'Friends' | 'Activity'): Promise<void> {
  await page.getByRole('button', { name: tab, exact: true }).click();
}
