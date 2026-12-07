import type { components } from '@maya-invest/edaya-api-client/schema';
import type { Page } from 'playwright';
import assert from 'node:assert/strict';
import { resolve } from 'node:path';

type Snapshot = components['schemas']['GetSettingsResponse'];
const getPath = '/core/platform/settings/get';
const updatePath = '/core/platform/settings/update';
const schoolTab = 'School defaults and limits';
const saveButton = 'Save changes';

async function save(page: Page) {
	const pending = page.waitForResponse(r => r.url().endsWith(updatePath));
	await page.getByRole('dialog').getByRole('button', { name: saveButton, exact: true }).click();
	return pending;
}
function settings(value: Snapshot) {
	const { revision: _revision, initializedAt: _initializedAt, ...fields } = value;
	return fields;
}

/** Section isolation, stale revision rejection and navigation against disposable backend data. */
export async function exerciseSettings(page: Page) {
	const warnings: string[] = [];
	const watchConsole = (message: import('playwright').ConsoleMessage) => {
		if (message.type() === 'warning' || message.type() === 'error')
			warnings.push(message.text());
	};
	page.on('console', watchConsole);
	try {
		let read = page.waitForResponse(r => r.url().endsWith(getPath));
		await page.getByRole('link', { name: 'Settings', exact: true }).click();
		const original: Snapshot = await (await read).json();
		await page.getByRole('heading', { name: 'Invitation delivery', exact: true }).waitFor();
		assert.equal(await page.getByRole('heading', { name: 'Portraits', exact: true }).count(), 0);
		await page.getByRole('button', { name: 'Edit Invitation delivery', exact: true }).click();
		assert.equal(await page.getByRole('dialog').getByRole('checkbox').count(), 1);
		assert.equal(await page.getByRole('dialog').getByRole('spinbutton').count(), 0);
		await page.getByLabel('Allow invitation sending', { exact: true }).check();
		await page.getByLabel('Reason for the change').fill('Browser invitation delivery qualification');
		const delivery = await save(page);
		assert(delivery.ok(), 'Save platform delivery section');
		const current: Snapshot = await delivery.json();
		assert.deepEqual(settings(current), { ...settings(original), accountInvitationsEnabled: true });
		await page.getByRole('dialog').waitFor({ state: 'hidden' });

		await page.getByRole('link', { name: schoolTab, exact: true }).click();
		await page.getByRole('heading', { name: 'Portraits', exact: true }).waitFor();
		assert.equal(new URL(page.url()).searchParams.get('tab'), 'schools');
		assert.equal(await page.getByRole('heading', { name: 'School creation', exact: true }).count(), 0);
		read = page.waitForResponse(r => r.url().endsWith(getPath));
		await page.reload();
		await read;
		await page.getByRole('button', { name: 'Edit Portraits', exact: true }).click();
		const portrait = page.getByLabel('Portrait size limit (bytes)', { exact: true });
		assert.equal(await page.getByRole('dialog').getByRole('spinbutton').count(), 1);
		assert.equal(await page.getByRole('dialog').getByRole('checkbox').count(), 0);
		await portrait.fill('255');
		assert.equal(await portrait.evaluate((input: HTMLInputElement) => input.checkValidity()), false);
		await portrait.fill('524288');
		await page.getByLabel('Reason for the change').fill('Browser portrait section qualification');
		const dismissal = page.waitForEvent('dialog');
		page.once('dialog', dialog => dialog.dismiss());
		await page.getByRole('button', { name: 'Close', exact: true }).click();
		await dismissal;
		await page.getByRole('dialog').waitFor();
		assert.equal(await portrait.inputValue(), '524288', 'Cancelled dismissal preserves draft');

		const concurrent = await page.context().newPage();
		let newer: Snapshot;
		try {
			await concurrent.goto(new URL('/settings?modal=edit-settings&modalTarget=school-creation', page.url()).href);
			await concurrent.getByLabel('Allow school creation invitations', { exact: true }).check();
			await concurrent.getByLabel('School creation invitation validity (days)', { exact: true }).fill('8');
			await concurrent.getByLabel('Reason for the change').fill('Concurrent platform policy qualification');
			const response = await save(concurrent);
			assert(response.ok());
			newer = await response.json();
			assert.deepEqual(settings(newer), { ...settings(current), creationInvitationsEnabled: true, creationInvitationTtlDays: 8 });
			await concurrent.getByRole('dialog').waitFor({ state: 'hidden' });
		}
		finally { await concurrent.close(); }
		const conflict = await save(page);
		assert.equal((await conflict.json()).code, 'ADMIN_REVISION_CONFLICT');
		await page.getByRole('alert').filter({ hasText: 'Settings changed since you opened this page.' }).waitFor();
		assert.equal(await portrait.inputValue(), '524288', 'Conflict preserves the draft');
		page.once('dialog', dialog => dialog.accept());
		await page.getByRole('button', { name: 'Close', exact: true }).click();
		await page.getByRole('dialog').waitFor({ state: 'hidden' });
		assert.equal(new URL(page.url()).searchParams.get('tab'), 'schools');
		assert.equal(new URL(page.url()).searchParams.has('modal'), false);
		read = page.waitForResponse(r => r.url().endsWith(getPath));
		await page.reload();
		assert.deepEqual(await (await read).json(), newer);
		await page.getByRole('button', { name: 'Edit Portraits', exact: true }).click();
		await portrait.fill('524288');
		await page.getByLabel('Reason for the change').fill('Browser portrait policy qualification');
		// Keep the write pending to exercise disabled controls without artificial timeouts.
		let release!: () => void;
		const held = new Promise<void>((resolve) => {
			release = resolve;
		});
		let reached!: () => void;
		const arrived = new Promise<void>((resolve) => {
			reached = resolve;
		});
		await page.route(`**${updatePath}`, async (route) => {
			reached();
			await held;
			await route.continue();
		});
		const pending = save(page);
		await arrived;
		try {
			assert(await page.getByRole('button', { name: 'Saving…', exact: true }).isDisabled());
			assert(await page.getByRole('button', { name: 'Close', exact: true }).isDisabled());
			assert(await portrait.isDisabled());
			await page.keyboard.press('Escape');
			await page.getByRole('dialog').waitFor();
		}
		finally { release(); }
		const written = await pending;
		await page.unroute(`**${updatePath}`);
		assert(written.ok());
		const result: Snapshot = await written.json();
		assert.deepEqual(settings(result), { ...settings(newer), profilePhotoMaxBytes: 524288 }, 'A school section preserves platform and Spark fields');
		await page.getByRole('dialog').waitFor({ state: 'hidden' });
		await page.getByRole('status').filter({ hasText: 'Settings saved.' }).waitFor();

		for (const [title, checkboxCount, numberCount] of [['Account invitations', 1, 1], ['Teacher sign-in codes', 2, 0], ['Ownership transfers', 0, 1]] as const) {
			await page.getByRole('button', { name: `Edit ${title}`, exact: true }).click();
			assert.equal(await page.getByRole('dialog').getByRole('checkbox').count(), checkboxCount);
			assert.equal(await page.getByRole('dialog').getByRole('spinbutton').count(), numberCount);
			await page.keyboard.press('Escape');
			await page.getByRole('dialog').waitFor({ state: 'hidden' });
		}
		await page.getByRole('heading', { name: 'Spark — Blocked', exact: true }).waitFor();
		await page.screenshot({ animations: 'disabled', path: resolve(import.meta.dirname, '../.webadmin-run/settings-schools-desktop.png'), fullPage: true });
		await page.getByRole('combobox', { name: /^(Language|Langue)$/ }).selectOption('fr');
		await page.getByRole('heading', { name: 'Paramètres', exact: true }).waitFor();
		await page.screenshot({ animations: 'disabled', path: resolve(import.meta.dirname, '../.webadmin-run/settings-schools-fr.png'), fullPage: true });
		await page.setViewportSize({ width: 390, height: 844 });
		await page.getByRole('combobox', { name: 'Mode de couleur' }).selectOption('dark');
		await page.screenshot({ animations: 'disabled', path: resolve(import.meta.dirname, '../.webadmin-run/settings-dark-fr-mobile.png'), fullPage: true });
		await page.evaluate(() => {
			document.documentElement.style.fontSize = '200%';
		});
		assert(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1), 'Settings must not overflow at 200% text on mobile');
		await page.getByRole('button', { name: 'Modifier : Codes de connexion enseignant', exact: true }).click();
		await page.getByRole('button', { name: 'Enregistrer les modifications', exact: true }).scrollIntoViewIfNeeded();
		await page.screenshot({ animations: 'disabled', path: resolve(import.meta.dirname, '../.webadmin-run/settings-dialog-mobile-large-text-fr.png') });
		await page.keyboard.press('Escape');
		await page.getByRole('dialog').waitFor({ state: 'hidden' });
		await page.evaluate(() => {
			document.documentElement.style.fontSize = '';
		});
		await page.getByRole('combobox', { name: 'Mode de couleur' }).selectOption('system');
		await page.setViewportSize({ width: 1440, height: 900 });
		await page.getByRole('combobox', { name: /^(Language|Langue)$/ }).selectOption('en');
		await page.getByRole('link', { name: 'Platform administration', exact: true }).click();
		await page.getByRole('heading', { name: 'School creation', exact: true }).waitFor();
		await page.screenshot({ animations: 'disabled', path: resolve(import.meta.dirname, '../.webadmin-run/settings-platform-desktop.png'), fullPage: true });
		await page.goBack();
		await page.getByRole('heading', { name: 'Portraits', exact: true }).waitFor();
		assert.equal(new URL(page.url()).searchParams.get('tab'), 'schools');
		await page.getByRole('button', { name: 'Edit Notification channels' }).click();
		await page.getByRole('dialog').getByLabel('WhatsApp').uncheck();
		await page.getByLabel('Reason for the change').fill('Channel restriction check');
		assert((await save(page)).ok());
		await page.getByRole('dialog').waitFor({ state: 'hidden' });
		assert.deepEqual(warnings.filter(message => !message.includes('Failed to load resource')), [], 'Settings must not emit Svelte ownership/lifecycle warnings');
	}
	finally { page.off('console', watchConsole); }
}
