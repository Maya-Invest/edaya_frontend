import assert from 'node:assert/strict';
import type { Browser } from 'playwright';

export async function verifyPhoneInvitation(browser: Browser, origin: string, apiOrigin: string) {
	const staffToken = 'fixture-staff-invitation-token-1234567890';
	const teacherToken = 'fixture-teacher-invitation-token-1234567890';
	for (const locale of ['en', 'fr']) {
		const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
		let submissions = 0;
		let otpStarts = 0;
		let redemptionId: string | undefined;
		try {
			await page.route(`${apiOrigin}/**`, async route => {
				const path = new URL(route.request().url()).pathname;
				let response: unknown = {};
				let status = 200;
				if (path.endsWith('/invitation-claims/verify')) {
					const { token } = route.request().postDataJSON();
					if (token === teacherToken) {
						response = { action: 'register', claim: 'fixture-claim-teacher', schoolName: 'École du Lac', kind: 'teacher', maskedContact: '•••5678', expiresAt: Date.now() + 900000 };
					}
					else {
						assert.equal(token, staffToken);
						response = { action: 'register', claim: 'fixture-claim-staff', schoolName: 'École du Lac', kind: 'staff', maskedContact: 'a•••@example.test', expiresAt: Date.now() + 900000 };
					}
				}
				else if (path.endsWith('/invitation-claims/complete')) {
					assert.equal(route.request().postDataJSON().claim, 'fixture-claim-staff');
					assert.deepEqual(route.request().postDataJSON().termsAcceptance, { accepted: true, version: 'v1', locale });
					submissions++;
					const { requestId, authenticatorCode } = route.request().postDataJSON();
					if (submissions === 1) {
						redemptionId = requestId;
						response = { state: 'enrollment_required', secret: 'fixture-secret', kind: 'staff', schoolId: 'school' };
					}
					else {
						assert.equal(requestId, redemptionId);
						assert.equal(authenticatorCode, '123456');
						response = { state: 'accepted', kind: 'staff', schoolId: 'school', recoveryCodes: ['fixture-recovery'] };
					}
				}
				else if (path.endsWith('/terms')) {
					response = { enforced: true, document: { version: 'v1', locale, documentHash: 'fixture', status: 'published', title: 'EDaya', sections: [] } };
				}
				else if (path.endsWith('/otp/start')) {
					otpStarts++;
				}
				else if (path.endsWith('/session') || path.endsWith('/access-token')) {
					status = 401;
				}
				await route.fulfill({ status, contentType: 'application/json', body: JSON.stringify(response) });
			});
			await page.addInitScript(value => localStorage.setItem('lang', value), locale);
			// Mobile role link on web renders the mobile-app fallback and never exposes web acceptance.
			await page.goto(`${origin}/invite/teacher/${teacherToken}`);
			await page.addStyleTag({ content: 'html { font-size: 200% !important; }' });
			await page.getByText(/École du Lac/).waitFor();
			await page.getByText('•••5678').waitFor();
			assert.equal(await page.locator('form button[type=submit]').count(), 0);

			// Staff role link renders contact confirmation + terms + privileged TOTP enrollment.
			await page.goto(`${origin}/invite/staff/${staffToken}`);
			await page.getByText('a•••@example.test', { exact: true }).waitFor();
			assert.equal(await page.evaluate(() => document.activeElement?.tagName), 'H1');
			const overflow = await page.evaluate(() => Array.from(document.querySelectorAll('main *')).filter(element => element.getBoundingClientRect().right > innerWidth + 1).map(element => element.tagName));
			assert.deepEqual(overflow, []);
			assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1), true);
			const contactCheckbox = page.locator('form input[type=checkbox]').first();
			const consent = page.getByTestId('auth-terms-accept');
			const confirm = page.locator('form button[type=submit]');
			assert.equal(await contactCheckbox.isChecked(), false);
			assert.equal(await consent.isChecked(), false);
			assert.equal(await confirm.isDisabled(), true);
			await contactCheckbox.check();
			assert.equal(await confirm.isDisabled(), true);
			await consent.check();
			assert.equal(await confirm.isEnabled(), true);
			await Promise.all([page.waitForResponse(response => response.url().endsWith('/invitation-claims/complete')), confirm.click()]);
			await page.locator('#factor').waitFor();
			assert.equal(await consent.isChecked(), true);
			await page.locator('#factor').fill('123456');
			await confirm.click();
			await page.getByText('fixture-recovery').waitFor();
			assert.equal(submissions, 2);
			assert.equal(otpStarts, 0);
		}
		finally {
			await page.close();
		}
	}
}
