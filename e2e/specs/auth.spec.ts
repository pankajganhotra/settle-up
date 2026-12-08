import { expect, test } from '@playwright/test';
import { codeField, expectSignedIn, openApp, signInWithPhone } from '../helpers/app';

test.describe('Auth: phone OTP sign-in', () => {
  test('new user signs up with a name and lands on Home', async ({ page }) => {
    await openApp(page);
    await signInWithPhone(page, '4155550101', 'Alice Test');
    await expect(page.getByRole('button', { name: /OWED TO YOU/ })).toBeVisible();
    await expect(page.getByRole('button', { name: /YOU OWE/ })).toBeVisible();
  });

  test('wrong code is rejected and the user stays on the code step', async ({ page }) => {
    await openApp(page);
    await page.getByRole('textbox', { name: 'Your name (new users)' }).fill('Mallory');
    await page.getByRole('textbox', { name: '415 555 0123' }).fill('4155550111');
    await page.getByRole('button', { name: 'Send code' }).click();
    await expect(page.getByRole('button', { name: 'Verify' })).toBeVisible();
    await codeField(page).fill('000000');
    await page.getByRole('button', { name: 'Verify' }).click();
    await expect(page.getByRole('button', { name: 'Verify' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Home' })).toHaveCount(0);
  });

  test('session survives a reload', async ({ page }) => {
    await openApp(page);
    await signInWithPhone(page, '4155550102', 'Bob Test');
    await openApp(page);
    await expectSignedIn(page);
  });

  test('sign out returns to login and the same phone signs back in', async ({ page }) => {
    await openApp(page);
    await signInWithPhone(page, '4155550103', 'Carol Test');
    await page.getByRole('button', { name: 'Settings' }).click();
    await page.getByRole('button', { name: 'Sign Out', exact: true }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'Sign Out', exact: true }).click();
    await expect(page.getByRole('button', { name: 'Send code' })).toBeVisible({ timeout: 60_000 });
    await signInWithPhone(page, '4155550103');
  });
});
