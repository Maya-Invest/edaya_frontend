import type { Lang } from '$lib/i18n';

function isValidCivilDate(year: number, month: number, day: number): boolean {
	if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day))
		return false;
	if (year < 1900 || year > 2199 || month < 1 || month > 12 || day < 1 || day > 31)
		return false;
	const check = new Date(Date.UTC(year, month - 1, day));
	return check.getUTCFullYear() === year && check.getUTCMonth() === month - 1 && check.getUTCDate() === day;
}

function toIsoDate(year: number, month: number, day: number): string {
	return `${String(year).padStart(4, '0')}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

/**
 * Parse user-typed or pasted dates into canonical `YYYY-MM-DD`.
 * Accepts ISO (`YYYY-MM-DD`, `YYYY/MM/DD`, ISO timestamps) and locale formats (`DD/MM/YYYY` in `fr`, `MM/DD/YYYY` in `en`).
 */
export function parseFlexibleDateInput(raw: string, language: Lang): string | null {
	const trimmed = raw.trim();
	if (!trimmed)
		return null;

	const isoMatch = trimmed.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s].*)?$/);
	if (isoMatch) {
		const year = Number.parseInt(isoMatch[1]!, 10);
		const month = Number.parseInt(isoMatch[2]!, 10);
		const day = Number.parseInt(isoMatch[3]!, 10);
		return isValidCivilDate(year, month, day) ? toIsoDate(year, month, day) : null;
	}

	const slashMatch = trimmed.match(/^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$/);
	if (slashMatch) {
		const first = Number.parseInt(slashMatch[1]!, 10);
		const second = Number.parseInt(slashMatch[2]!, 10);
		const year = Number.parseInt(slashMatch[3]!, 10);
		let day: number;
		let month: number;
		if (language === 'fr') {
			day = first;
			month = second;
		}
		else if (first > 12 && second <= 12) {
			day = first;
			month = second;
		}
		else {
			month = first;
			day = second;
		}
		return isValidCivilDate(year, month, day) ? toIsoDate(year, month, day) : null;
	}

	return null;
}

/** Format a canonical `YYYY-MM-DD` date into locale display format (`DD/MM/YYYY` in FR, ISO `YYYY-MM-DD` in EN). */
export function formatDateForDisplay(iso: string, language: Lang): string {
	const match = iso.trim().match(/^(\d{4})-(\d{2})-(\d{2})/);
	if (!match)
		return '';
	const [, year, month, day] = match;
	return language === 'fr' ? `${day}/${month}/${year}` : `${year}-${month}-${day}`;
}

export function dateInputPlaceholder(language: Lang): string {
	return language === 'fr' ? 'JJ/MM/AAAA' : 'YYYY-MM-DD';
}
