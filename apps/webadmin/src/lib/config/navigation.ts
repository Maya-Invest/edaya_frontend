import type { PlatformMe, PlatformPermission } from '../auth/platform-session';

export const navItems: readonly {
	href: string;
	label: string;
	french: string;
	permission?: PlatformPermission;
	permissions?: readonly PlatformPermission[];
}[] = [
	{ href: '/', label: 'Overview', french: 'Vue d’ensemble' },
	{ href: '/tenants', label: 'Schools & Organizations', french: 'Écoles et organisations', permissions: ['PLATFORM_ORGANIZATION_READ', 'PLATFORM_SCHOOL_READ', 'PLATFORM_INVITATION_READ'] },
	{
		href: '/users',
		label: 'Operators',
		french: 'Opérateurs',
		permission: 'PLATFORM_USER_READ',
	},
	{ href: '/integrations', label: 'Integrations', french: 'Intégrations', permission: 'S2S_CLIENT_READ' },
	{ href: '/settings', label: 'Settings', french: 'Paramètres', permission: 'PLATFORM_SETTINGS_READ' },
	{ href: '/support', label: 'Support', french: 'Assistance', permission: 'PLATFORM_SUPPORT_READ' },
	{
		href: '/operations',
		label: 'School Activities',
		french: 'Activités des écoles',
		permissions: ['PLATFORM_NOTIFICATION_LOG_READ', 'PLATFORM_OPERATIONS_READ', 'PLATFORM_ACCOUNT_READ'],
	},
	{ href: '/activity', label: 'Admin Activity', french: 'Activité administrative', permission: 'PLATFORM_AUDIT_READ' },
	{ href: '/account', label: 'My account', french: 'Mon compte' },
];
export function visibleNavigation(me: PlatformMe | null) {
	return navItems.filter(
		item =>
			item.permissions ? item.permissions.some(permission => me?.permissions.includes(permission)) : !item.permission || (me?.permissions.includes(item.permission) ?? false),
	);
}
