import type brand from '../../../../design-system/tokens.json';

type Brand = typeof brand;
const px = (value: number) => `${value}px`;
const rem = (value: number) => `${value / 16}rem`;

// Only the build adapter loads the manifest. Components import the class names below.
export function adminThemes({ colors, radius, type, space, logo }: Brand) {
	const target = 44;
	const geometry = {
		'--radius-selector': px(radius.badge),
		'--radius-field': px(radius.action),
		'--radius-box': px(radius.collection),
		'--size-field': px(target / 10),
		'--size-selector': rem(space.xs),
		'--border': '1px',
		'--depth': '0',
		'--noise': '0',
		'--cardtitle-fs': rem(type.section),
		'--card-fs': rem(type.compact),
		'--edaya-target': px(target),
		'--edaya-logo': px(logo.minimumWidth.horizontal),
		'--edaya-field': px(radius.field),
		'--edaya-filter': px(radius.action),
		'--edaya-collection': px(radius.collection),
		'--edaya-navigation': '0px',
		'--edaya-dialog': px(radius.dialog),
		'--edaya-warning-line': 'var(--color-warning-content)',
		'--edaya-row': px(target + space.xs),
	};

	function palette(mode: keyof Brand['colors']) {
		const c = colors[mode];
		return {
			'name': `edaya-${mode}`,
			'default': mode === 'light',
			'prefersdark': mode === 'dark',
			'color-scheme': mode,
			...geometry,
			'--root-bg': c.background,
			'--color-base-100': c.card,
			'--color-base-200': c.muted,
			'--color-base-300': c.border,
			'--color-base-content': c.foreground,
			'--color-primary': c.primary,
			'--color-primary-content': c['primary-foreground'],
			'--color-secondary': c.secondary,
			'--color-secondary-content': c['secondary-foreground'],
			'--color-accent': c.accent,
			'--color-accent-content': c['primary-foreground'],
			'--color-neutral': c.foreground,
			'--color-neutral-content': c.card,
			'--color-info': c.sky,
			'--color-info-content': c['primary-foreground'],
			'--color-success': c.success,
			'--color-success-content': c['success-foreground'],
			'--color-error': c.destructive,
			'--color-error-content': c['destructive-foreground'],
			'--color-warning': c['highlight-soft'],
			'--color-warning-content': c.highlight,
			'--edaya-input': c.input,
			'--edaya-info': c.sky,
			'--edaya-info-soft': c['sky-soft'],
			'--edaya-success': c.success,
			'--edaya-success-soft': c['success-soft'],
			'--edaya-error': c.destructive,
			'--edaya-error-soft': c['destructive-soft'],
			'--edaya-muted': c['muted-foreground'],
		};
	}

	// The daisyUI theme plugin supplies all built-in tokens for these names.
	// Resolve aliases on the root so nested roles inherit the native shapes and colors.
	function defaults(mode: 'light' | 'dark') {
		return {
			'name': mode,
			'--root-bg': 'var(--color-base-200)',
			'--edaya-field': 'var(--radius-field)',
			'--edaya-filter': 'var(--radius-field)',
			'--edaya-collection': 'var(--radius-box)',
			'--edaya-navigation': 'var(--radius-field)',
			'--edaya-dialog': 'var(--radius-box)',
			'--edaya-input': 'var(--color-base-content)',
			'--edaya-info-soft': 'var(--color-info)',
			'--edaya-info': 'var(--color-info-content)',
			'--edaya-success-soft': 'var(--color-success)',
			'--edaya-success': 'var(--color-success-content)',
			'--edaya-error-soft': 'var(--color-error)',
			'--edaya-error': 'var(--color-error-content)',
			'--edaya-muted': 'var(--color-base-content)',
			'--edaya-warning-line': mode === 'dark' ? 'var(--color-warning)' : 'var(--color-warning-content)',
		};
	}

	// Nested daisyUI themes inherit the selected palette and change only role tokens.
	function role(name: string, tokens: Record<string, string>) {
		return { 'name': `edaya-${name}`, 'color-scheme': 'inherit', '--root-bg': 'transparent', ...tokens };
	}
	const surface = { '--radius-box': 'var(--edaya-collection)', '--root-bg': 'var(--color-base-100)' };
	return [
		palette('light'),
		palette('dark'),
		defaults('light'),
		defaults('dark'),
		role('surface', surface),
		role('filters', { ...surface, '--edaya-field': 'var(--edaya-filter)' }),
		role('field', {
			'--radius-field': 'var(--edaya-field)',
			'--color-neutral': 'var(--edaya-input)',
		}),
		role('rows', { '--radius-field': 'var(--edaya-navigation)' }),
		role('dialog', { '--radius-box': 'var(--edaya-dialog)' }),
		role('drawer', { '--radius-box': '0px' }),
		role('title', {
			'--cardtitle-fs': `clamp(${rem(type.mobilePage)}, calc(${rem(type.section)} + 1vw), ${rem(type.webPage)})`,
		}),
		role('feedback', {
			'--color-info': 'var(--edaya-info-soft)',
			'--color-info-content': 'var(--edaya-info)',
			'--color-success': 'var(--edaya-success-soft)',
			'--color-success-content': 'var(--edaya-success)',
			'--color-error': 'var(--edaya-error-soft)',
			'--color-error-content': 'var(--edaya-error)',
			'--color-neutral': 'var(--color-base-200)',
			'--color-neutral-content': 'var(--edaya-muted)',
		}),
	];
}

// daisyUI owns the appearance and interaction states. Utilities here handle layout.
const target = 'min-h-(--edaya-target) min-w-(--edaya-target)';
const button = `btn h-auto max-w-full py-2 ${target}`;
const field = 'min-h-(--edaya-target) h-auto py-2 min-w-0 max-w-full';
const card = 'card card-border';
const primary = `${button} btn-primary`;
export const design = {
	frame: 'mx-auto max-w-screen-2xl px-4 md:px-6 wrap-anywhere',
	workspace: 'card-body min-w-0 gap-6 p-0 pb-6',
	title: 'card-title font-heading',
	card,
	panel: `${card} min-w-0 gap-4 p-4`,
	collection: `${card} min-w-0 @container`,

	dialog: 'modal-box wrap-anywhere p-4 md:p-6',
	dialogBody: 'card-body @container gap-4 p-0',
	editor: 'w-[calc(100%-32px)] max-w-lg max-h-[calc(100dvh-32px)]',
	detail: 'h-dvh max-h-dvh w-full max-w-none lg:w-1/2',
	menu: 'h-dvh max-h-dvh w-full max-w-xs',

	primary,
	secondary: `${button} btn-outline in-data-[palette=edaya]:btn-primary`,
	quiet: `${button} btn-ghost`,
	danger: `${button} btn-error in-data-[palette=edaya]:btn-outline`,
	destructive: `${button} btn-error`,
	add: `btn btn-primary btn-circle ${target} shrink-0`,
	icon: `btn btn-circle btn-outline ${target} shrink-0`,
	rowIcon: `btn btn-circle btn-ghost ${target} shrink-0`,
	selected: primary,
	tab: button,
	link: 'link in-data-[palette=edaya]:link-primary',
	skip: 'btn btn-primary sr-only focus:not-sr-only',

	input: `input input-neutral focus-within:input-primary ${field}`,
	select: `select select-neutral focus-within:select-primary ${field}`,
	textarea: 'textarea textarea-neutral focus-within:textarea-primary w-full min-h-24',
	checkbox: 'checkbox checkbox-primary shrink-0',
	check: 'flex min-h-(--edaya-target) items-center gap-2 py-1',
	fieldset: 'fieldset min-w-0',
	legend: 'fieldset-legend',

	table: 'table block w-full table-fixed @2xl:table',
	column: 'fieldset-legend table-cell h-(--edaya-target) px-4 py-0 whitespace-normal',
	row: 'block py-2 @2xl:table-row @2xl:h-(--edaya-row)',
	cell: 'block min-w-0 px-4 py-2 @2xl:table-cell @2xl:py-0',
	recordLabel: 'fieldset-legend block py-0 whitespace-normal',
	facts: 'grid grid-cols-1 gap-x-4 gap-y-2 @min-[480px]:grid-cols-2',

	notice: 'alert alert-soft',
	error: 'alert alert-error',
	success: 'alert alert-success',
	info: 'alert alert-info',
	warning: 'alert alert-warning',
	spinner: 'loading loading-spinner',
	spinnerSmall: 'loading loading-spinner loading-sm',
	progress: 'progress progress-primary',

	status: 'badge h-auto min-h-6 max-w-full',
	count: 'badge badge-soft badge-primary',
	filterCount: 'badge badge-primary',
	brandBadge: 'badge badge-primary badge-sm',
	school: 'badge badge-info badge-lg shrink-0',
	successBadge: 'badge-success',
	neutralBadge: 'badge-neutral',
	infoBadge: 'badge-info',
	errorBadge: 'badge-error',
	primaryBadge: 'badge-primary',
	warningBadge: 'badge-warning',

	statistic: 'stat flex h-full min-w-0 flex-col gap-2 p-4',
	value: 'stat-value mt-auto whitespace-normal',
	indicator: 'badge badge-sm',
};

export const chart = {
	grid: 'var(--color-base-300)',
	total: { color: 'var(--color-primary)', dash: 'none' },
	failed: { color: 'var(--color-error)', dash: '8 4' },
	uncertain: { color: 'var(--edaya-warning-line)', dash: '2 4' },
} as const;
