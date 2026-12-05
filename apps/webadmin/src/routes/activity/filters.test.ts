import { expect, test } from 'bun:test';
import { activityFilters } from './filters';

test('activity date filters use inclusive UTC day boundaries', () => {
	expect(activityFilters(new URLSearchParams('from=2026-12-03&to=2026-12-04&schoolId=school&outcome=denied'))).toEqual({ schoolId: 'school', outcome: 'denied', from: '2026-12-03T00:00:00.000Z', to: '2026-12-04T23:59:59.999Z' });
	expect(activityFilters(new URLSearchParams('from=2024-02-29'))).toEqual({ from: '2024-02-29T00:00:00.000Z' });
});

test('malformed or normalized date deep links cannot throw or silently change the requested day', () => {
	for (const value of ['2026-12-03T00:00:00Z', '2026-02-30', '2025-02-29', '2026-99-99', 'Infinity', '12/03/2026', '']) {
		expect(activityFilters(new URLSearchParams({ from: value, to: value }))).toEqual({});
	}
});
