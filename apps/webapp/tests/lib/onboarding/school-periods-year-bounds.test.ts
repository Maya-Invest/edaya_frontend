import type { OnboardingSchoolDraft } from '$lib/onboarding/types';
import {
	createInitialPeriods,
	periodTemplateDates,
	recalculatePeriodsForYearBounds,
} from '$lib/onboarding/school-periods';
import { describe, expect, it } from 'bun:test';

function makeSchoolDraft(overrides: Partial<OnboardingSchoolDraft> = {}): OnboardingSchoolDraft {
	const academicYearStart = overrides.academicYearStart ?? '2026-09-01';
	const academicYearEnd = overrides.academicYearEnd ?? '2027-06-30';
	const periodType = overrides.periodType ?? 'semester';
	return {
		name: 'Lycée Lumière',
		shortName: 'LL',
		city: 'Dakar',
		country: 'SN',
		timezone: 'Africa/Dakar',
		academicYearLabel: '2026-2027',
		academicYearStart,
		academicYearEnd,
		periodType,
		periods: overrides.periods ?? createInitialPeriods(periodType, academicYearStart, academicYearEnd),
		...overrides,
	};
}

describe('onboarding academic period bounds', () => {
	it('ends semester 1 on Jan 31 of the end year and starts semester 2 on Feb 1', () => {
		const s1 = periodTemplateDates('semester', 0, '2026-09-01', '2027-06-30');
		const s2 = periodTemplateDates('semester', 1, '2026-09-01', '2027-06-30');

		expect(s1).toEqual({ start: '2026-09-01', end: '2027-01-31' });
		expect(s2).toEqual({ start: '2027-02-01', end: '2027-06-30' });
	});

	it('recalculates untouched periods when the academic year start or end changes', () => {
		const initial = makeSchoolDraft({
			academicYearStart: '2026-09-01',
			academicYearEnd: '2027-06-30',
		});

		const updated = recalculatePeriodsForYearBounds(
			{
				...initial,
				academicYearStart: '2027-10-01',
				academicYearEnd: '2028-07-15',
			},
			'2026-09-01',
			'2027-06-30',
		);

		expect(updated.periods[0]?.start).toBe('2027-10-01');
		expect(updated.periods[0]?.end).toBe('2028-01-31');
		expect(updated.periods[1]?.start).toBe('2028-02-01');
		expect(updated.periods[1]?.end).toBe('2028-07-15');
	});

	it('preserves manually edited period dates when the academic year changes', () => {
		const initial = makeSchoolDraft({
			academicYearStart: '2026-09-01',
			academicYearEnd: '2027-06-30',
		});
		const edited = {
			...initial,
			periods: [
				{ ...initial.periods[0]!, end: '2027-02-10' },
				initial.periods[1]!,
			],
		};

		const updated = recalculatePeriodsForYearBounds(
			{
				...edited,
				academicYearStart: '2027-09-05',
				academicYearEnd: '2028-06-25',
			},
			'2026-09-01',
			'2027-06-30',
		);

		expect(updated.periods[0]?.start).toBe('2026-09-01');
		expect(updated.periods[0]?.end).toBe('2027-02-10');
		expect(updated.periods[1]?.start).toBe('2028-02-01');
		expect(updated.periods[1]?.end).toBe('2028-06-25');
	});
});
