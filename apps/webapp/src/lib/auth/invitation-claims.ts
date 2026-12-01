import type { components } from '$lib/api/schema';
import { createSchoolClient } from '@maya-invest/edaya-api-client';
import { resetBootstrapSession } from './bootstrap';
import { authClient } from './client';
import { authTransport } from './transport';

export const invitationClaims = createSchoolClient<components['schemas']>(authTransport).public;

export async function switchInvitationAccount() {
	const response = await authClient.signOut();
	if (response.error)
		throw new Error('sign_out_failed');
	resetBootstrapSession();
}
