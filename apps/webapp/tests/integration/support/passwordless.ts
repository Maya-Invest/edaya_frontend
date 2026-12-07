import type { Page } from 'playwright';
import { readFile } from 'node:fs/promises';
import { resolveAuthUrl } from './integration-hosts';

export async function peekOtp(email: string, channel = 'email', challenge?: string): Promise<string> {
  const mailbox = process.env.EDAYA_TEST_OTP_FILE;
  if (mailbox) {
    const messages = (await readFile(mailbox, 'utf8')).trim().split('\n').filter(Boolean)
      .map(line => JSON.parse(line) as { channel: string; destination: string; code: string });
    const delivery = messages.findLast(message => message.channel === channel && message.destination === email.trim().toLowerCase());
    if (!delivery || !/^\d{6}$/.test(delivery.code)) throw new Error('Required OTP transport delivery missing');
    return delivery.code;
  }
  const authUrl = resolveAuthUrl();
  if (!challenge) throw new Error('Challenge-based OTP access requires the current challenge or a private captured mailbox');
  const response = await fetch(`${authUrl}/auth/edaya/testing/otp`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ challenge }) });
  if (!response.ok) throw new Error(`Local OTP peek failed (${response.status})`);
  return (await response.json() as { otp: string }).otp;
}

export async function sendOtpThroughUi(page: Page, email: string): Promise<void> {
  await page.locator('[data-testid="auth-identifier"]:visible').fill(email);
  await page.locator('[data-testid="auth-terms"]:visible [role="status"]').filter({ hasText: /Loading|Chargement/ }).waitFor({ state: 'hidden' });
  const acceptance = page.locator('[data-testid="auth-terms-accept"]:visible');
  if (await acceptance.count()) await acceptance.check();
  const sent = page.waitForResponse(response => response.url().endsWith('/auth/edaya/otp/start'));
  await page.locator('[data-testid="auth-submit"]:visible').click();
  const response = await sent;
  if (!response.ok()) throw new Error(`OTP send failed (${response.status()})`);
  await page.locator('[data-testid="auth-code"]:visible').waitFor({ state: 'visible' });
}

export async function verifyOtpThroughUi(page: Page, _email: string): Promise<void> {
  await revealTestCode(page);
  const verifying = page.waitForResponse(response => response.url().endsWith('/auth/edaya/otp/verify'));
  await page.locator('[data-testid="auth-submit"]:visible').click();
  if ((await (await verifying).json()).state === 'registration_required') {
    const registering = page.waitForResponse(response => response.url().endsWith('/auth/edaya/registration/complete'));
    await page.locator('[data-state="registration_required"]:visible [data-testid="auth-submit"]').click();
    const response = await registering;
    if (!response.ok()) throw new Error(`Account registration failed (${response.status()})`);
    await response.finished();
  }
}

export async function passwordlessApiLogin(page: Page, origin: string, email: string): Promise<void> {
  const authUrl = resolveAuthUrl();
  const headers = { origin, 'content-type': 'application/json' };
  const sent = await page.request.post(`${authUrl}/auth/edaya/otp/start`, { headers, data: { kind: 'email', value: email, channel: 'email' } });
  if (!sent.ok()) throw new Error(`OTP send failed (${sent.status()})`);
  const { challenge } = await sent.json();
  let verified = await page.request.post(`${authUrl}/auth/edaya/otp/verify`, { headers, data: { challenge, code: await peekOtp(email, 'email', challenge) } });
  const outcome = await verified.json();
  if (outcome.state === 'registration_required') {
    verified = await page.request.post(`${authUrl}/auth/edaya/registration/complete`, { headers, data: { challenge, proof: outcome.proof } });
  }
  if (!verified.ok() || (await verified.json()).state !== 'complete') throw new Error('Completed Account authentication required');
}

export async function revealTestCode(page: Page, purpose = 'login'): Promise<string> {
  const target = page.locator(`[data-testid="auth-panel"][data-purpose="${purpose}"]:visible`);
  let autoVerified = false;
  const watchVerify = (request: import('playwright').Request) => {
    if (request.url().endsWith('/auth/edaya/otp/verify')) autoVerified = true;
  };
  page.on('request', watchVerify);
  try {
    await target.getByTestId('auth-test-reveal').click();
    await target.getByTestId('auth-test-entered').waitFor();
    const code = await target.getByTestId('auth-code').inputValue();
    if (!/^\d{6}$/.test(code)) throw new Error('Test code was not entered into verification input');
    await page.waitForTimeout(100);
    if (autoVerified) throw new Error('Entering test code must not verify automatically');
    return code;
  } finally {
    page.off('request', watchVerify);
  }
}
