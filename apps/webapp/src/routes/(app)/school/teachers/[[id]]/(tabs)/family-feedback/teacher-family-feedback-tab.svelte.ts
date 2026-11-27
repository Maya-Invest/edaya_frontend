import type { StaffFeedbackTeacherTarget } from '$lib/api/family-feedback-types';
import type { PageQueryRequest } from '../../../lib/teacher-page-status';
import type { TeachersPageState } from '../../../teachers-page.svelte';
import { academicContext } from '$lib/academic/context.svelte';
import { loadStaffFeedbackTeacherTargets } from '$lib/api/family-feedback-data';
import { getBrowserSchoolClient } from '$lib/api/school-client';
import { getContext, setContext } from 'svelte';
import { resolveTeacherPageLoad } from '../../../lib/teacher-page-status';
import { teacherDetailIdFromUrl } from '../../../lib/teacher-selectors';

const TEACHER_FAMILY_FEEDBACK_TAB_KEY = Symbol('teacher-family-feedback-tab');

export interface TeacherFamilyFeedbackTabSlice {
	teacherId: string;
	targets: StaffFeedbackTeacherTarget[];
}

export class TeacherFamilyFeedbackTabState {
	slice = $state<TeacherFamilyFeedbackTabSlice | null>(null);

	constructor(private readonly _getPage: () => TeachersPageState) {}

	clear() {
		this.slice = null;
	}

	targetsFor(teacherId: string): StaffFeedbackTeacherTarget[] {
		return this.slice?.teacherId === teacherId ? this.slice.targets : [];
	}

	query() {
		return (url: URL, request?: PageQueryRequest) => resolveTeacherPageLoad(url, {
			empty: () => ({}),
			load: async (signal) => {
				const teacherId = teacherDetailIdFromUrl(url);
				if (!teacherId) {
					return {};
				}
				const academicYearId = academicContext.yearId || undefined;
				const targets = await loadStaffFeedbackTeacherTargets(
					getBrowserSchoolClient(),
					{ teacherId, academicYearId },
					signal,
				);
				signal.throwIfAborted();
				this.slice = { teacherId, targets };
				return {};
			},
			hasItems: () => true,
			errorMessage: 'Unable to load family feedback targets.',
		}, request);
	}
}

export function setTeacherFamilyFeedbackTabState(state: TeacherFamilyFeedbackTabState) {
	setContext(TEACHER_FAMILY_FEEDBACK_TAB_KEY, state);
}

export function getTeacherFamilyFeedbackTabState() {
	return getContext<TeacherFamilyFeedbackTabState>(TEACHER_FAMILY_FEEDBACK_TAB_KEY);
}
