export const ui = $state({ locale: 'fr' as 'fr' | 'en' });
const localeKey = 'edaya-admin-locale';

export function restoreLocale() {
	try {
		const saved = localStorage.getItem(localeKey);
		if (saved === 'en' || saved === 'fr')
			ui.locale = saved;
	}
	catch { /* Language selection also works when browser storage is unavailable. */ }
	document.documentElement.lang = ui.locale;
}

export function selectLocale(locale: string) {
	if (locale !== 'en' && locale !== 'fr')
		return;
	ui.locale = locale;
	document.documentElement.lang = locale;
	try {
		localStorage.setItem(localeKey, locale);
	}
	catch { /* Keep the selected language for this visit. */ }
}

export function t(en: string, fr: string): string {
	return ui.locale === 'fr' ? fr : en;
}

const dateOptions = { timeZone: 'UTC', dateStyle: 'medium', timeStyle: 'medium' } as const;
const dates = {
	en: new Intl.DateTimeFormat('en', dateOptions),
	fr: new Intl.DateTimeFormat('fr', dateOptions),
};

export function timestamp(value: string | null | undefined, empty = '—') {
	if (!value)
		return empty;
	const date = Date.parse(value);
	return Number.isNaN(date) ? value : `${dates[ui.locale].format(date)} UTC`;
}
