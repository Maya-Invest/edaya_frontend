import type { PageQueryRequest } from '$lib/queries/page-status';
import type { ClassesPageState } from '../classes-page.svelte';
import type { ClassesPageSlice } from './classes-helpers';
import { academicContext } from '$lib/academic/context.svelte';
import { listAllEntityPages, staffAssignmentsForClassGroup } from '$lib/api/entity-list-filters';
import { safeOptionalEntityList } from '$lib/api/safe-entity-access';
import { fetchStaffMembers } from '$lib/api/staff-data';
import { loadPermissionCatalog } from '$lib/api/staff-permission-assignments-data';
import { queryClient } from '$lib/queries/client';
import { listPageHasItems, resolvePageLoad } from '$lib/queries/page-status';
import { ApiError } from '@maya-invest/edaya-api-client';
import { classGroupIdFromUrl, emptyClassesSlice } from './classes-helpers';

export async function loadClassesSlice(): Promise<ClassesPageSlice> {
	return {
		classCount: academicContext.classes.length,
	};
}

export function queryClassesListPage(state: ClassesPageState) {
	return (url: URL, request?: PageQueryRequest) => resolvePageLoad(url, {
		empty: () => emptyClassesSlice(),
		load: async (signal) => {
			try {
				await state.loadStaffDirectory();
			}
			catch (error) {
				if (!(error instanceof ApiError && (error.status === 403 || error.status === 401))) {
					throw error;
				}
			}

			const data = await loadClassesSlice();
			signal.throwIfAborted();
			state.applySlice(data);
			return data;
		},
		hasItems: listPageHasItems,
	}, request);
}

export async function ensureClassGroupDrawerSelection(
	state: ClassesPageState,
	classGroupId: string,
): Promise<boolean> {
	if (!state.classGroupById(classGroupId)) {
		return false;
	}

	try {
		await state.loadStaffDirectory();
		return true;
	}
	catch (error) {
		if (error instanceof ApiError && (error.status === 403 || error.status === 401)) {
			return true;
		}
		throw error;
	}
}

export async function fetchClassGroupStaffAssignments(classGroupId: string) {
	const client = queryClient();
	return client.entities.staffAssignments.list(staffAssignmentsForClassGroup(classGroupId));
}

export async function fetchStaffDirectory() {
	const client = queryClient();
	const schoolId = academicContext.schools[0]?.id ?? '';
	if (!schoolId) {
		return [];
	}

	return fetchStaffMembers(client, {
		schoolId,
		academicYearId: academicContext.yearId,
	});
}

export async function fetchTeachersDirectory() {
	const client = queryClient();
	const schoolId = academicContext.schools[0]?.id ?? '';
	if (!schoolId) {
		return [];
	}
	return safeOptionalEntityList(() =>
		listAllEntityPages(query => client.entities.teachers.list(query), {
			baseQuery: { schoolId },
		}),
	);
}

export async function fetchPermissionCatalogEntries() {
	return loadPermissionCatalog(queryClient());
}

export function queryClassGroupProfile(state: ClassesPageState) {
	return (url: URL, request?: PageQueryRequest) => resolvePageLoad(url, {
		empty: () => ({}),
		load: async (signal) => {
			signal.throwIfAborted();
			const id = classGroupIdFromUrl(url);
			if (id)
				await state.loadProfileTeachers(id);
			signal.throwIfAborted();
			return {};
		},
		hasItems: () => true,
		errorMessage: 'Unable to load class teachers.',
	}, request);
}
