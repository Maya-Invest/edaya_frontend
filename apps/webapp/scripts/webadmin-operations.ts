import type { Page } from 'playwright';
import assert from 'node:assert/strict';
import { Buffer } from 'node:buffer';
import { createHmac } from 'node:crypto';
import { exerciseSettings } from './webadmin-settings';

/** Real UI mutations. API keys and authenticator material stay only in process memory. */
export async function exerciseAdministration(page: Page) {
	const outcomes: { id: string; status: string }[] = [];
	const record = (id: string) => outcomes.push({ id, status: 'passed' });
	const dialog = () => page.getByRole('dialog');
	const submit = async (path: string, button = 'Confirm') => {
		const response = page.waitForResponse(r => r.url().endsWith(path) && r.request().method() === 'POST');
		await dialog().getByRole('button', { name: button, exact: true }).click();
		const result = await response;
		assert(result.ok(), `${path}: ${result.status()} ${JSON.stringify(await result.json())}`);
		await dialog().waitFor({ state: 'hidden' });
	};
	await exerciseSettings(page);
	record('system-settings-revision-and-spark-block');

	await page.getByRole('link', { name: 'Organizations', exact: true }).click();
	await page.getByRole('button', { name: 'Add organization', exact: true }).click();
	await dialog().getByLabel('Name', { exact: true }).fill('Browser organization');
	await dialog().getByLabel('Email', { exact: true }).fill('contact@edaya.test');
	await submit('/core/platform/organizations/save', 'Save');
	await page.getByRole('cell', { name: 'Browser organization', exact: true }).waitFor();
	await page.getByRole('link', { name: 'Schools', exact: true }).click();
	await page.getByRole('button', { name: 'Manage access' }).click();
	await page.getByLabel('School access active').uncheck();
	await dialog().locator('select').selectOption({ label: 'Browser organization' });
	await page.getByLabel('Reason', { exact: true }).fill('Browser suspension qualification');
	await submit('/core/platform/schools/update');
	await page.getByRole('cell', { name: 'Suspended', exact: true }).waitFor();
	await page.getByRole('button', { name: 'Manage access' }).click();
	await page.getByLabel('School access active').check();
	await page.getByLabel('Reason', { exact: true }).fill('Browser reactivation qualification');
	await submit('/core/platform/schools/update');
	record('organization-membership-school-suspension-reactivation');

	await page.getByRole('link', { name: 'Creation invitations', exact: true }).click();
	await page.getByRole('button', { name: 'Invite by email' }).click();
	await page.getByLabel('Recipient email').fill('customer@edaya.test');
	await submit('/core/platform/creation-invitations/issue', 'Send email');
	await page.getByRole('cell', { name: 'customer@edaya.test' }).waitFor();
	assert.equal(await page.locator('a[href*="token="]').count(), 0);
	await page.getByRole('button', { name: 'Revoke', exact: true }).click();
	await submit('/core/platform/creation-invitations/act');
	record('email-only-creation-invitation-and-revocation');

	await page.getByRole('link', { name: 'Integrations', exact: true }).click();
	await page.getByRole('button', { name: 'Create integration' }).click();
	await dialog().getByLabel('School ID', { exact: true }).fill('browser-school');
	await page.getByLabel('Client name').fill('browser-integration');
	await dialog().getByRole('checkbox').first().check();
	let pending = page.waitForResponse(r => r.url().endsWith('/core/platform/integrations/create'));
	await dialog().getByRole('button', { name: 'Confirm', exact: true }).click();
	assert((await pending).ok(), 'Integration creation');
	await page.getByRole('heading', { name: 'Save this API key' }).waitFor();
	const firstKey = await page.locator('[data-sensitive]').textContent();
	assert(firstKey && firstKey.length > 20);
	await page.getByRole('button', { name: 'I saved the key' }).click();
	assert.equal(await page.locator('[data-sensitive]').count(), 0);
	await page.getByRole('button', { name: 'Edit', exact: true }).click();
	await page.getByLabel('Reason', { exact: true }).fill('Browser scope qualification');
	await submit('/core/platform/integrations/update');
	await page.getByRole('button', { name: 'Rotate key', exact: true }).click();
	await page.getByLabel('Reason', { exact: true }).fill('Browser rotation qualification');
	pending = page.waitForResponse(r => r.url().endsWith('/core/platform/integrations/rotate'));
	await dialog().getByRole('button', { name: 'Confirm', exact: true }).click();
	assert((await pending).ok());
	await page.getByRole('heading', { name: 'Save this API key' }).waitFor();
	assert.notEqual(await page.locator('[data-sensitive]').textContent(), firstKey);
	await page.getByRole('button', { name: 'I saved the key' }).click();
	await page.getByRole('button', { name: 'Revoke', exact: true }).click();
	await page.getByLabel('Reason', { exact: true }).fill('Browser revocation qualification');
	await submit('/core/platform/integrations/revoke');
	await page.getByRole('cell', { name: 'Revoked', exact: true }).waitFor();
	record('integration-create-edit-rotate-revoke-secret-hygiene');

	await page.getByRole('link', { name: 'Support', exact: true }).click();
	await page.getByRole('button', { name: 'Open case', exact: true }).click();
	await dialog().getByLabel('School ID').fill('browser-school');
	await page.getByLabel('Subject', { exact: true }).fill('Browser support case');
	await page.getByLabel('Description', { exact: true }).fill('Qualification of school support');
	await submit('/core/platform/support/create');
	await page.getByRole('button', { name: 'Reply / note', exact: true }).click();
	await page.getByLabel('Message', { exact: true }).fill('Internal qualification note');
	await page.getByLabel('Internal note (hidden from the school)').check();
	await submit('/core/platform/support/reply');
	await page.getByRole('button', { name: 'Request access', exact: true }).click();
	await page.getByLabel('School summary', { exact: true }).check();
	await submit('/core/platform/support/request-access');
	await page.getByRole('link', { name: 'Temporary access', exact: true }).click();
	await page.getByRole('cell', { name: /requested/i }).waitFor();
	assert.equal(await page.getByRole('button', { name: 'School summary', exact: true }).count(), 0);
	record('support-internal-note-and-owner-consent-required');

	await page.getByRole('link', { name: 'Operations', exact: true }).click();
	await page.getByRole('link', { name: 'Account diagnostics', exact: true }).click();
	await page.getByLabel('Verified account email').fill('customer@edaya.test');
	await page.getByRole('button', { name: 'Inspect', exact: true }).click();
	await page.getByRole('heading', { name: 'customer@edaya.test' }).waitFor();
	await page.getByRole('button', { name: 'Revoke all sessions' }).click();
	await page.getByLabel('Reason', { exact: true }).fill('Browser account revoke qualification');
	await submit('/core/platform/accounts/revoke-sessions');
	await page.getByRole('link', { name: 'Activity', exact: true }).click();
	await page.getByRole('cell', { name: 'platform.settings.update', exact: true }).first().waitFor();
	const malformedActivityLink = new URL('/activity', page.url());
	malformedActivityLink.searchParams.set('from', '2026-12-03T00:00:00Z');
	malformedActivityLink.searchParams.set('to', '2026-02-30');
	await page.goto(malformedActivityLink.href);
	await page.getByRole('cell', { name: 'platform.settings.update', exact: true }).first().waitFor();
	assert.equal(await page.locator('[data-sensitive]').count(), 0);
	record('account-diagnostics-session-revocation-audit');
	return outcomes;
}

export function authenticatorCode(secret: string) {
	const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
	let bits = '';
	for (const letter of secret.replace(/=+$/, '').toUpperCase()) bits += alphabet.indexOf(letter).toString(2).padStart(5, '0');
	const bytes = Buffer.from(bits.match(/.{8}/g)!.map(value => Number.parseInt(value, 2)));
	const counter = Buffer.alloc(8);
	counter.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000)));
	const digest = createHmac('sha1', bytes).update(counter).digest();
	const offset = digest[digest.length - 1]! & 15;
	return String((digest.readUInt32BE(offset) & 0x7FFFFFFF) % 1000000).padStart(6, '0');
}
