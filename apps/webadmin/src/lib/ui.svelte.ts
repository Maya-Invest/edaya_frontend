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
