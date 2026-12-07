import { t } from '$lib/ui.svelte';

const labels: Record<string, [string, string]> = {
	PLATFORM_USER_READ: ['View operators', 'Consulter les opérateurs'],
	PLATFORM_USER_MANAGE: ['Manage operators', 'Gérer les opérateurs'],
	PLATFORM_SCHOOL_READ: ['View schools', 'Consulter les écoles'],
	PLATFORM_SCHOOL_MANAGE: ['Manage school access', 'Gérer l’accès aux écoles'],
	PLATFORM_SETTINGS_READ: ['View system settings', 'Consulter les paramètres du système'],
	PLATFORM_SETTINGS_MANAGE: ['Manage system settings', 'Gérer les paramètres du système'],
	PLATFORM_ORGANIZATION_READ: ['View organizations', 'Consulter les organisations'],
	PLATFORM_ORGANIZATION_MANAGE: ['Manage organizations', 'Gérer les organisations'],
	PLATFORM_INVITATION_READ: ['View creation invitations', 'Consulter les invitations de création'],
	PLATFORM_INVITATION_MANAGE: ['Manage creation invitations', 'Gérer les invitations de création'],
	PLATFORM_SUPPORT_READ: ['View support cases', 'Consulter les demandes d’assistance'],
	PLATFORM_SUPPORT_MANAGE: ['Manage support cases', 'Gérer les demandes d’assistance'],
	PLATFORM_SUPPORT_ACCESS: ['Request consented support access', 'Demander un accès d’assistance consenti'],
	PLATFORM_ACCOUNT_READ: ['Inspect accounts', 'Consulter les comptes'],
	PLATFORM_ACCOUNT_SESSIONS_REVOKE: ['Revoke account sessions', 'Révoquer les sessions des comptes'],
	PLATFORM_AUDIT_READ: ['View activity history', 'Consulter l’historique d’activité'],
	PLATFORM_OPERATIONS_READ: ['View operations', 'Consulter les opérations'],
	PLATFORM_OPERATIONS_RETRY: ['Retry eligible operations', 'Relancer les opérations admissibles'],
	PLATFORM_ANALYTICS_READ: ['View adoption metrics', 'Consulter les indicateurs d’adoption'],
	PLATFORM_NOTIFICATION_LOG_READ: ['Inspect notification deliveries', 'Consulter les envois de notifications'],
	S2S_CLIENT_READ: ['View integrations', 'Consulter les intégrations'],
	S2S_CLIENT_MANAGE: ['Manage integration credentials', 'Gérer les accès des intégrations'],
};
export function permissionLabel(permission: string) {
	const label = labels[permission];
	return label ? t(...label) : permission;
}
