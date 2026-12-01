import type { getBrowserSchoolClient } from '$lib/api/school-client';
import {
	classGroupScope,
	recordsForFieldIds,
	teacherAssignmentsForClassSubjects,
} from '$lib/api/entity-list-filters';
import { t } from '$lib/i18n';
import { get } from 'svelte/store';

type SchoolClient = ReturnType<typeof getBrowserSchoolClient>;

async function listOrEmpty<T>(load: () => Promise<T[] | null | undefined>): Promise<T[]> {
	return (await load()) ?? [];
}

async function deleteEntityIds(
	deleteOne: (id: string) => Promise<unknown>,
	batchDelete: ((input: { ids: string[] }) => Promise<unknown>) | undefined,
	ids: readonly string[],
): Promise<void> {
	const uniqueIds = [...new Set(ids.filter(Boolean))];
	if (uniqueIds.length === 0) {
		return;
	}
	if (batchDelete && uniqueIds.length > 1) {
		await batchDelete({ ids: uniqueIds });
		return;
	}
	for (const id of uniqueIds) {
		await deleteOne(id);
	}
}

export class ClassGroupDeleteBlockedError extends Error {
	constructor(message: string) {
		super(message);
		this.name = 'ClassGroupDeleteBlockedError';
	}
}

export async function cleanupClassGroupDependencies(
	client: SchoolClient,
	classGroupId: string,
): Promise<void> {
	const enrollmentHistory = await listOrEmpty(() =>
		client.entities.enrollments.list({ ...classGroupScope(classGroupId), $limit: 1 }),
	);
	if (enrollmentHistory.length > 0) {
		throw new ClassGroupDeleteBlockedError(get(t)('classGroups.deleteBlockedHistory'));
	}

	const classSubjects = await listOrEmpty(() =>
		client.entities.classSubjects.list(classGroupScope(classGroupId)),
	);
	if (classSubjects.some(subject => subject.subjectId)) {
		throw new ClassGroupDeleteBlockedError(get(t)('classGroups.deleteBlockedCurriculum'));
	}
	const classSubjectIds = classSubjects.map(entry => entry.id);

	const [
		teacherAssignmentsByClass,
		teacherAssignmentsBySubject,
		staffAssignments,
		resourceAssignments,
		schedules,
		classSubjectMatters,
	] = await Promise.all([
		listOrEmpty(() => client.entities.teacherAssignments.list(classGroupScope(classGroupId))),
		classSubjectIds.length > 0
			? listOrEmpty(() => client.entities.teacherAssignments.list(
					teacherAssignmentsForClassSubjects(classSubjectIds),
				))
			: Promise.resolve([]),
		listOrEmpty(() => client.entities.staffAssignments.list(classGroupScope(classGroupId))),
		listOrEmpty(() => client.entities.resourceAssignments.list(classGroupScope(classGroupId))),
		listOrEmpty(() => client.entities.schedules.list(classGroupScope(classGroupId))),
		classSubjectIds.length > 0
			? listOrEmpty(() => client.entities.classSubjectMatters.list(
					recordsForFieldIds('classSubjectId', classSubjectIds),
				))
			: Promise.resolve([]),
	]);
	// Lessons, assessments and attendance hang off class subjects, which the server refuses to delete,
	// so they never need clearing here; the server reports anything that still blocks the class.

	await deleteEntityIds(
		id => client.commands.removeTeacherAssignment({ teacherAssignmentId: id }),
		undefined,
		[
			...teacherAssignmentsByClass.map(entry => entry.id),
			...teacherAssignmentsBySubject.map(entry => entry.id),
		],
	);

	await deleteEntityIds(
		id => client.commands.removeStaffAssignment({ staffAssignmentId: id }),
		undefined,
		staffAssignments.map(entry => entry.id),
	);

	await deleteEntityIds(
		id => client.entities.resourceAssignments.delete({ id }),
		client.entities.resourceAssignments.batchDelete.bind(client.entities.resourceAssignments),
		resourceAssignments.map(entry => entry.id),
	);

	await deleteEntityIds(
		id => client.entities.schedules.delete({ id }),
		client.entities.schedules.batchDelete.bind(client.entities.schedules),
		schedules.map(entry => entry.id),
	);

	await deleteEntityIds(
		id => client.entities.classSubjectMatters.delete({ id }),
		client.entities.classSubjectMatters.batchDelete.bind(client.entities.classSubjectMatters),
		classSubjectMatters.map(entry => entry.id),
	);

	await deleteEntityIds(
		id => client.entities.classSubjects.delete({ id }),
		client.entities.classSubjects.batchDelete.bind(client.entities.classSubjects),
		classSubjectIds,
	);
}
