import {
	dateInputPlaceholder,
	formatDateForDisplay,
	parseFlexibleDateInput,
} from '$lib/date/date-input';
import { describe, expect, it } from 'bun:test';

describe('flexible locale date input parsing and formatting', () => {
	it('parses French DD/MM/YYYY and ISO YYYY-MM-DD dates into canonical ISO strings', () => {
		expect(parseFlexibleDateInput('15/03/2014', 'fr')).toBe('2014-03-15');
		expect(parseFlexibleDateInput('05-09-2026', 'fr')).toBe('2026-09-05');
		expect(parseFlexibleDateInput('2014-03-15', 'fr')).toBe('2014-03-15');
		expect(parseFlexibleDateInput('2014-03-15T12:00:00Z', 'fr')).toBe('2014-03-15');
	});

	it('parses English MM/DD/YYYY dates and falls back when day exceeds 12', () => {
		expect(parseFlexibleDateInput('03/15/2014', 'en')).toBe('2014-03-15');
		expect(parseFlexibleDateInput('15/03/2014', 'en')).toBe('2014-03-15');
		expect(parseFlexibleDateInput('2026-09-01', 'en')).toBe('2026-09-01');
	});

	it('rejects impossible calendar dates and non-date strings', () => {
		expect(parseFlexibleDateInput('31/02/2026', 'fr')).toBeNull();
		expect(parseFlexibleDateInput('29/02/2025', 'fr')).toBeNull();
		expect(parseFlexibleDateInput('29/02/2024', 'fr')).toBe('2024-02-29');
		expect(parseFlexibleDateInput('not a date', 'fr')).toBeNull();
		expect(parseFlexibleDateInput('', 'fr')).toBeNull();
	});

	it('formats canonical dates and placeholders per locale', () => {
		expect(formatDateForDisplay('2014-03-15', 'fr')).toBe('15/03/2014');
		expect(formatDateForDisplay('2014-03-15', 'en')).toBe('2014-03-15');
		expect(dateInputPlaceholder('fr')).toBe('JJ/MM/AAAA');
		expect(dateInputPlaceholder('en')).toBe('YYYY-MM-DD');
	});
});
