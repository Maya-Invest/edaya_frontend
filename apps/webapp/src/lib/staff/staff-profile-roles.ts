import { listAllEntityPages } from '$lib/api/entity-list-filters';
import { safeOptionalEntityList } from '$lib/api/safe-entity-access';
import { getBrowserSchoolClient } from '$lib/api/school-client';

export type BuiltinStaffProfileRole
	= | 'directeur'
		| 'deputy_director'
		| 'studies_director'
		| 'educateur'
		| 'cpe'
		| 'secretary'
		| 'accountant'
		| 'it_admin';

export type StaffProfileRole = BuiltinStaffProfileRole | (string & {});

export const STAFF_PROFILE_ROLES = [
	'directeur',
	'deputy_director',
	'studies_director',
	'educateur',
	'cpe',
	'secretary',
	'accountant',
	'it_admin',
] as const satisfies readonly BuiltinStaffProfileRole[];

export const DEFAULT_STAFF_PROFILE_ROLE: StaffProfileRole = 'secretary';

export const SELECTABLE_STAFF_PROFILE_ROLES: readonly {
	value: BuiltinStaffProfileRole;
	labelKey: `staff.role.${BuiltinStaffProfileRole}`;
}[] = STAFF_PROFILE_ROLES.map(value => ({
	value,
	labelKey: `staff.role.${value}` as const,
}));

export interface StaffRoleOption {
	value: string;
	label: string;
}

const KNOWN_TRANSLATED_STAFF_ROLES = new Set<string>([
	...STAFF_PROFILE_ROLES,
	'owner',
	'staff',
	'prof_principal',
	'professeur',
	'Teacher',
	'Administrator',
	'Nurse',
	'Counselor',
]);

export function isStaffProfileRole(value: string | null | undefined): value is BuiltinStaffProfileRole {
	return Boolean(value && (STAFF_PROFILE_ROLES as readonly string[]).includes(value));
}

export function formatStaffRoleLabel(
	role: string | null | undefined,
	translate: (key: string) => string,
	options?: readonly StaffRoleOption[],
): string {
	const value = role?.trim() ?? '';
	if (!value)
		return translate('staff.role.staff');
	const matched = options?.find(option => option.value === value);
	if (matched)
		return matched.label;
	if (KNOWN_TRANSLATED_STAFF_ROLES.has(value))
		return translate(`staff.role.${value}`);
	return value;
}

export async function loadSchoolStaffRoleOptions(
	schoolId: string,
	translate: (key: string) => string,
): Promise<StaffRoleOption[]> {
	const fallback = SELECTABLE_STAFF_PROFILE_ROLES.map(entry => ({
		value: entry.value,
		label: translate(entry.labelKey),
	}));
	if (!schoolId)
		return fallback;
	const client = getBrowserSchoolClient();
	const rows = await safeOptionalEntityList(() =>
		listAllEntityPages(query => client.entities.staffRoles.list(query), { baseQuery: { schoolId } }),
	);
	const active = rows.filter(row => row.isActive);
	if (active.length === 0)
		return fallback;
	return active.map((row) => {
		if (isStaffProfileRole(row.shortName)) {
			return {
				value: row.shortName,
				label: translate(`staff.role.${row.shortName}`),
			};
		}
		return {
			value: row.name,
			label: row.name,
		};
	});
}

/** Live API field; published `@maya-invest/edaya-api-client` may lag the backend OpenAPI. */
export interface StaffMemberProfileRolePatch {
	profileRole?: StaffProfileRole | null;
}
