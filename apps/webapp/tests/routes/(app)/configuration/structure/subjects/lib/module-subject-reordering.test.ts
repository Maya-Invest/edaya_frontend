import type { Subject } from '$lib/types/school';
import { describe, expect, it } from 'bun:test';
import {
	buildSubjectReorderAssignments,
	moveItemInList,
} from '../../../../../../../src/routes/(app)/configuration/structure/subjects/lib/module-groups';

function makeSubject(overrides: Partial<Subject> & { id: string; name: string }): Subject {
	return {
		classId: 'cls-1',
		categoryId: 'cat-1',
		category: 'General',
		color: 'mint',
		isOptional: false,
		teacher: '',
		hoursPerWeek: 0,
		description: '',
		...overrides,
	};
}

describe('buildSubjectReorderAssignments', () => {
	const subjects: Subject[] = [
		makeSubject({ id: 's1', name: 'Math', reportModuleId: 'm1', reportOrder: 1 }),
		makeSubject({ id: 's2', name: 'Physics', reportModuleId: 'm1', reportOrder: 2 }),
		makeSubject({ id: 's3', name: 'Chemistry', reportModuleId: 'm1', reportOrder: 3 }),
		makeSubject({ id: 's4', name: 'History', reportModuleId: 'm2', reportOrder: 1 }),
		makeSubject({ id: 's5', name: 'Art', reportModuleId: undefined, reportOrder: 1 }),
	];

	it('reorders a subject within the same module before another subject', () => {
		const result = buildSubjectReorderAssignments(subjects, 's3', 'm1', 's1');
		expect(result).toEqual([
			{ subjectId: 's3', moduleId: 'm1', order: 1 },
			{ subjectId: 's1', moduleId: 'm1', order: 2 },
			{ subjectId: 's2', moduleId: 'm1', order: 3 },
		]);
	});

	it('moves a subject across modules and re-indexes both source and target modules', () => {
		const result = buildSubjectReorderAssignments(subjects, 's2', 'm2', 's4');
		expect(result).toEqual([
			{ subjectId: 's2', moduleId: 'm2', order: 1 },
			{ subjectId: 's4', moduleId: 'm2', order: 2 },
			{ subjectId: 's1', moduleId: 'm1', order: 1 },
			{ subjectId: 's3', moduleId: 'm1', order: 2 },
		]);
	});

	it('moves a subject into the ungrouped bucket when targetModuleId is null', () => {
		const result = buildSubjectReorderAssignments(subjects, 's4', null);
		expect(result).toEqual([
			{ subjectId: 's5', moduleId: null, order: 1 },
			{ subjectId: 's4', moduleId: null, order: 2 },
		]);
	});

	it('returns an empty assignment list when dragging onto itself or unknown subject', () => {
		expect(buildSubjectReorderAssignments(subjects, 's1', 'm1', 's1')).toEqual([]);
		expect(buildSubjectReorderAssignments(subjects, 'missing', 'm1')).toEqual([]);
	});
});

describe('moveItemInList', () => {
	it('moves an element to a new index without mutating the source array', () => {
		const source = ['m1', 'm2', 'm3'];
		expect(moveItemInList(source, 2, 0)).toEqual(['m3', 'm1', 'm2']);
		expect(moveItemInList(source, 0, 2)).toEqual(['m2', 'm3', 'm1']);
		expect(source).toEqual(['m1', 'm2', 'm3']);
	});

	it('returns a shallow copy unchanged for out-of-range or identical indices', () => {
		const source = ['m1', 'm2'];
		expect(moveItemInList(source, 1, 1)).toEqual(['m1', 'm2']);
		expect(moveItemInList(source, -1, 0)).toEqual(['m1', 'm2']);
		expect(moveItemInList(source, 0, 5)).toEqual(['m1', 'm2']);
	});
});
