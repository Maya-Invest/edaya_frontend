import type { components } from '@maya-invest/edaya-api-client/schema';
import { page } from '$app/state';
import { platform, errorMessage } from '$lib/api/client';
import { can } from '$lib/auth/platform-session';
import { createAdministrationList, createAdministrationMutation } from '$lib/state/administration.svelte';

type School = components['schemas']['ListSchoolsResponse']['items'][number];
type Invitation = components['schemas']['ListCreationInvitationsResponse']['items'][number];
export function createSchoolsState() {
	const organization = $derived(page.url.searchParams.get('organization'));
	const access = $derived(page.url.searchParams.get('access'));
	const schools = createAdministrationList('PLATFORM_SCHOOL_READ', input => platform.platformUsers.listSchools({
		...input,
		...(organization !== null ? { organizationId: organization || null } : {}),
		...(access === 'active' || access === 'suspended' ? { active: access === 'active' } : {}),
	}));
	const invitations = createAdministrationList('PLATFORM_INVITATION_READ', input => platform.platformUsers.listCreationInvitations(input));
	const mutation = createAdministrationMutation(() => {
		schools.refresh();
		invitations.refresh();
	});
	let editing = $state<'school' | 'invite' | 'resend' | 'revoke' | ''>('');
	let draft = $state({ schoolId: '', revision: 0, active: true, organizationId: null as string | null, reason: '' });
	let email = $state('');
	let locale = $state<'en' | 'fr'>('fr');
	let target = $state<Invitation>();
	let organizations = $state<components['schemas']['ListOrganizationsResponse']['items']>([]);
	let organizationsLoading = $state(false);
	let organizationsError = $state('');
	let organizationRefresh = $state(0);
	$effect(() => {
		const me = schools.admission.me;
		void organizationRefresh;
		let current = true;
		organizations = [];
		organizationsError = '';
		const allowed = can(me, 'PLATFORM_ORGANIZATION_READ');
		organizationsLoading = allowed;
		if (allowed) {
			void (async () => {
				const found: typeof organizations = [];
				for (let offset = 0; ; offset += 100) {
					if (!current)
						break;
					const result = await platform.platformUsers.listOrganizations({ limit: 100, offset });
					found.push(...result.items);
					if (result.items.length < 100)
						break;
				}
				if (current)
					organizations = found;
			})().catch((error) => {
				if (current)
					organizationsError = errorMessage(error);
			}).finally(() => {
				if (current)
					organizationsLoading = false;
			});
		}
		return () => {
current = false;
};
	});
	return { schools, invitations, mutation, get organizationsLoading() {
return organizationsLoading;
}, get organizationsError() {
return organizationsError;
}, refreshOrganizations() {
organizationRefresh++;
}, get tab() {
			return invitations.allowed && (page.url.searchParams.get('tab') === 'invitations' || (!schools.allowed && !can(schools.admission.me, 'PLATFORM_ORGANIZATION_READ'))) ? 'invitations' : 'schools';
		}, get editing() {
			return editing;
		}, get draft() {
			return draft;
		}, get organizations() {
			return organizations;
		}, get target() {
			return target;
		}, get email() {
			return email;
		}, set email(value: string) {
			email = value;
		}, get locale() {
			return locale;
		}, set locale(value: 'en' | 'fr') {
			locale = value;
		}, edit(row: School) {
			draft = { schoolId: row.id, revision: row.revision, active: row.policy.active, organizationId: row.policy.organizationId, reason: '' };
			editing = 'school';
			mutation.reset();
		}, invite() {
			email = '';
			locale = 'fr';
			editing = 'invite';
			mutation.reset();
		}, act(row: Invitation, action: 'resend' | 'revoke') {
			target = row;
			editing = action;
			mutation.reset();
		}, close() {
			if (!mutation.saving)
				editing = '';
		}, async save() {
			let result: unknown;
			if (editing === 'school')
				result = await mutation.run('school.update', draft, input => platform.platformUsers.updateSchool(input));
			else if (editing === 'invite')
				result = await mutation.run('invitation.issue', { email, locale }, input => platform.platformUsers.issueCreationInvitation(input));
			else if (target && (editing === 'resend' || editing === 'revoke'))
				result = await mutation.run(`invitation.${editing}`, { id: target.id, revision: target.revision, action: editing }, input => platform.platformUsers.actCreationInvitation(input));
			if (result)
				editing = '';
		} };
}
