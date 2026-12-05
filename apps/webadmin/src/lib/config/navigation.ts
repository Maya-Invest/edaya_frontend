import type { PlatformMe, PlatformPermission } from '../auth/platform-session';

export const navItems: readonly {
	href: string;
	label: string;
	french: string;
	permission?: PlatformPermission;
	permissions?: readonly PlatformPermission[];
}[] = [
	{ href: '/', label: 'Overview', french: 'Vue d’ensemble' },
	{ href: '/tenants', label: 'Schools', french: 'Écoles', permissions: ['PLATFORM_SCHOOL_READ', 'PLATFORM_INVITATION_READ'] },
	{ href: '/organizations', label: 'Organizations', french: 'Organisations', permission: 'PLATFORM_ORGANIZATION_READ' },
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
		label: 'Operations',
		french: 'Opérations',
		permissions: ['PLATFORM_NOTIFICATION_LOG_READ', 'PLATFORM_OPERATIONS_READ', 'PLATFORM_ACCOUNT_READ'],
	},
	{ href: '/activity', label: 'Activity', french: 'Activité', permission: 'PLATFORM_AUDIT_READ' },
	{ href: '/account', label: 'My account', french: 'Mon compte' },
];
export function visibleNavigation(me: PlatformMe | null) {
	return navItems.filter(
		item =>
			item.permissions ? item.permissions.some(permission => me?.permissions.includes(permission)) : !item.permission || (me?.permissions.includes(item.permission) ?? false),
	);
}
