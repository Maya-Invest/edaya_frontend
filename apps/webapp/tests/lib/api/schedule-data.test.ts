import { describe, expect, test } from 'bun:test';
import { mapTimetableSchedules } from '$lib/api/schedule-data';

describe('mapTimetableSchedules', () => {
	test('maps lesson schedules with subject name as subject label', () => {
		const schedules = mapTimetableSchedules(
			'cg-1',
			[{
				id: 'sched-math',
				schoolId: 'school-1',
				classGroupId: 'cg-1',
				scheduleKind: 'lesson',
				classSubjectId: 'cs-math',
				title: 'Algèbre',
				isRecurring: true,
				dayOfWeek: 'wednesday',
				startTime: '15:00',
				endTime: '16:00',
				specificDate: null,
			}],
			[{
				id: 'cs-math',
				classGroupId: 'cg-1',
				subjectId: 'subj-math',
				completedPercentage: 0,
				chapterCount: 0,
				completedChapterCount: 0,
				ongoingChapterCount: 0,
				participationRevision: 0,
				isOffered: true,
			}],
			[{
				id: 'subj-math',
				schoolId: 'school-1',
				gradeLevelId: 'grade-6',
				academicYearId: 'year-1',
				name: 'Mathématiques',
				categoryId: 'cat-science',
				color: 'mint',
				isOptional: false,
				reportOrder: 0,
			}],
		);

		expect(schedules).toHaveLength(1);
		expect(schedules[0]?.scheduleKind).toBe('lesson');
		expect(schedules[0]?.classSubjectId).toBe('cs-math');
		expect(schedules[0]?.subject).toBe('Mathématiques');
	});
});
