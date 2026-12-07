import type { Browser, Page } from 'playwright';
import { uniqueOnboardingEmail } from '../support/capture';
import {
	assertRevokedInvite,
	inviteStaffFromOwnerPage,
	resendInvitationFromProfile,
	withIsolatedPage,
} from '../support/invite';

export async function runInviteRevoked(
	ownerPage: Page,
	browser: Browser,
	base: string,
): Promise<void> {
	const email = uniqueOnboardingEmail();
	const originalToken = await inviteStaffFromOwnerPage(ownerPage, base, email);
	const { token } = await resendInvitationFromProfile(ownerPage, email, originalToken);
	if (!token || token === originalToken) {
		throw new Error('Resend did not replace the previous invitation token');
	}

	await withIsolatedPage(browser, async (page) => {
		await assertRevokedInvite(page, base, originalToken, email);
	});
}
