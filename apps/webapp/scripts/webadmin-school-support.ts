import type { Page } from 'playwright';
import assert from 'node:assert/strict';

/** Consent is exercised in a separate owner's session, followed by live suspension. */
export async function exerciseOwnerSupport(owner: Page, admin: Page, base: string) {
	const subject = 'Owner consent browser case';
	const saveOwner = async (path: string) => {
		const response = owner.waitForResponse(r => r.url().endsWith(path) && r.request().method() === 'POST');
		await owner.getByRole('dialog').getByRole('button', { name: /save|enregistrer/i }).click();
		const result = await response;
		assert(result.ok(), `School support HTTP ${result.status()}`);
		await owner.getByRole('dialog').waitFor({ state: 'hidden' });
		return result.json();
	};
	await owner.goto(`${base}/school/administration?tab=support`);
	await owner.getByRole('button', { name: /Open support case|Ouvrir un dossier d’assistance/i }).click();
	await owner.getByLabel(/^(Subject|Objet)$/).fill(subject);
	await owner.getByLabel('Description', { exact: true }).fill('Verify consent and minimal support during suspension');
	const supportCase = await saveOwner('/core/school-administration/support/create');
	await admin.getByRole('link', { name: 'Support', exact: true }).click();
	const row = admin.getByRole('row').filter({ hasText: subject });
	await row.getByRole('button', { name: 'Request access', exact: true }).click();
	await admin.getByLabel('School summary', { exact: true }).check();
	await admin.getByRole('dialog').getByRole('button', { name: 'Confirm', exact: true }).click();
	await admin.getByRole('dialog').waitFor({ state: 'hidden' });
	await owner.reload();
	await owner.getByRole('button', { name: /Review and approve|Vérifier et approuver/ }).click();
	await saveOwner('/core/school-administration/support/decide-access');
	await admin.getByRole('link', { name: 'Temporary access', exact: true }).click();
	await admin.getByRole('button', { name: 'School summary', exact: true }).click();
	await admin.getByRole('dialog').getByText('Invited browser school', { exact: true }).waitFor();
	await admin.getByRole('dialog').getByRole('button', { name: 'Close', exact: true }).click();
	await owner.getByRole('button', { name: /^(Revoke|Révoquer)$/ }).click();
	await saveOwner('/core/school-administration/support/decide-access');
	await admin.reload();
	await admin.getByRole('cell', { name: 'Revoked', exact: false }).waitFor();
	assert.equal(await admin.getByRole('button', { name: 'School summary', exact: true }).count(), 0);

	await admin.getByRole('link', { name: 'Schools', exact: true }).click();
	const school = admin.getByRole('row').filter({ hasText: 'Invited browser school' });
	const setActive = async (active: boolean) => {
		await school.getByRole('button', { name: 'Manage access' }).click();
		await admin.getByLabel('School access active').setChecked(active);
		await admin.getByLabel('Reason', { exact: true }).fill('Owner support browser qualification');
		await admin.getByRole('dialog').getByRole('button', { name: 'Confirm', exact: true }).click();
		await admin.getByRole('dialog').waitFor({ state: 'hidden' });
	};
	await setActive(false);
	await owner.goto(`${base}/support?schoolId=${encodeURIComponent(supportCase.schoolId)}`);
	await owner.getByText(/School access is suspended|L’accès à l’école est suspendu/).waitFor();
	await owner.getByRole('button', { name: /^(Reply|Répondre)$/ }).click();
	await owner.getByRole('dialog').getByLabel(/^(Reply|Réponse)$/).fill('Owner can request assistance while suspended');
	await saveOwner('/core/school-administration/support/reply');
	await setActive(true);
	await owner.goto(`${base}/school/administration?tab=preferences`);
	await owner.getByRole('button', { name: /Edit preferences|Modifier les préférences/ }).waitFor();
	return [{ id: 'owner-consent-read-revoke-and-suspended-support', status: 'passed' }];
}
