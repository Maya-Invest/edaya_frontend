import type { ReportModule } from '$lib/types/report-cards';
import type { Subject } from '$lib/types/school';

export interface SubjectModuleAssignment {
	subjectId: string;
	moduleId: string | null;
	order: number;
}

/** Configuration totals always use every member, independently of display filters. */
export function groupModuleSubjects(subjects: readonly Subject[], modules: readonly ReportModule[], matches: (subject: Subject) => boolean, filtered: boolean) {
	const ordered = [...subjects].sort((a, b) => (a.reportOrder ?? 0) - (b.reportOrder ?? 0) || a.name.localeCompare(b.name) || a.id.localeCompare(b.id));
	const groups = [...modules].sort((a, b) => a.order - b.order || a.id.localeCompare(b.id)).map((module) => {
		const members = ordered.filter(subject => subject.reportModuleId === module.id);
		return { id: module.id, module, members, items: members.filter(matches), coefficientSum: members.reduce((sum, subject) => sum + (subject.coefficient ?? 0), 0), missingCoefficients: members.some(subject => subject.coefficient == null) };
	});
	const members = ordered.filter(subject => !subject.reportModuleId);
	return [...groups, { id: 'ungrouped', module: undefined, members, items: members.filter(matches), coefficientSum: 0, missingCoefficients: false }].filter(group => !filtered || group.items.length > 0);
}

/**
 * Compute updated `{ subjectId, moduleId, order }` assignments when moving a subject
 * into `targetModuleId` (or `null` for ungrouped), optionally before `beforeSubjectId`.
 */
export function buildSubjectReorderAssignments(
	subjects: readonly Subject[],
	draggedId: string,
	targetModuleId: string | null,
	beforeSubjectId?: string,
): SubjectModuleAssignment[] {
	const dragged = subjects.find(subject => subject.id === draggedId);
	if (!dragged || (beforeSubjectId && beforeSubjectId === draggedId))
		return [];

	const sourceModuleId = dragged.reportModuleId ?? null;
	const sortMembers = (list: Subject[]) =>
		[...list].sort((a, b) => (a.reportOrder ?? 0) - (b.reportOrder ?? 0) || a.name.localeCompare(b.name) || a.id.localeCompare(b.id));

	const targetMembers = sortMembers(
		subjects.filter(subject => (subject.reportModuleId ?? null) === targetModuleId && subject.id !== draggedId),
	);
	const insertIndex = beforeSubjectId
		? targetMembers.findIndex(subject => subject.id === beforeSubjectId)
		: -1;
	if (insertIndex >= 0) {
		targetMembers.splice(insertIndex, 0, dragged);
	}
	else {
		targetMembers.push(dragged);
	}

	const assignments: SubjectModuleAssignment[] = targetMembers.map((subject, index) => ({
		subjectId: subject.id,
		moduleId: targetModuleId,
		order: index + 1,
	}));

	if (sourceModuleId !== targetModuleId) {
		const remainingSource = sortMembers(
			subjects.filter(subject => (subject.reportModuleId ?? null) === sourceModuleId && subject.id !== draggedId),
		);
		for (let index = 0; index < remainingSource.length; index += 1) {
			assignments.push({
				subjectId: remainingSource[index]!.id,
				moduleId: sourceModuleId,
				order: index + 1,
			});
		}
	}

	return assignments;
}

export function moveItemInList<T>(items: readonly T[], fromIndex: number, toIndex: number): T[] {
	if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0 || fromIndex >= items.length || toIndex >= items.length)
		return [...items];
	const next = [...items];
	const [moved] = next.splice(fromIndex, 1);
	next.splice(toIndex, 0, moved!);
	return next;
}
