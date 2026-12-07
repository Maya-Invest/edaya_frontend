<script lang="ts">
	import type { HTMLInputAttributes } from 'svelte/elements';
	import {
		dateInputPlaceholder,
		formatDateForDisplay,
		parseFlexibleDateInput,
	} from '$lib/date/date-input';
	import { lang, t } from '$lib/i18n';
	import { CalendarDays } from '$lib/icons';
	import { cn } from '$lib/utils';

	let {
		value = $bindable(''),
		class: className,
		id,
		name,
		min,
		max,
		required = false,
		disabled = false,
		readonly = false,
		placeholder,
		onchange,
		oninput,
		...restProps
	}: Omit<HTMLInputAttributes, 'type' | 'value' | 'onchange' | 'oninput'> & {
		value?: string;
		min?: string;
		max?: string;
		onchange?: (value: string) => void;
		oninput?: (value: string) => void;
	} = $props();

	let textEl = $state<HTMLInputElement | null>(null);
	let pickerEl = $state<HTMLInputElement | null>(null);
	let text = $state('');
	let focused = $state(false);

	const effectivePlaceholder = $derived(placeholder ?? dateInputPlaceholder($lang));

	function syncValidity(rawText: string, canonical: string) {
		if (!textEl)
			return;
		const trimmed = rawText.trim();
		if (!trimmed) {
			textEl.setCustomValidity('');
			return;
		}
		if (!canonical) {
			textEl.setCustomValidity($t('form.invalid'));
			return;
		}
		if (min && canonical < min) {
			textEl.setCustomValidity($t('form.invalid'));
			return;
		}
		if (max && canonical > max) {
			textEl.setCustomValidity($t('form.invalid'));
			return;
		}
		textEl.setCustomValidity('');
	}

	$effect(() => {
		const canonical = (value ?? '').trim().slice(0, 10);
		if (!focused) {
			text = canonical ? formatDateForDisplay(canonical, $lang) : '';
		}
		syncValidity(text, canonical);
	});

	function commitValue(nextCanonical: string, emitChange = false) {
		if (value !== nextCanonical) {
			value = nextCanonical;
		}
		oninput?.(nextCanonical);
		if (emitChange) {
			onchange?.(nextCanonical);
		}
	}

	function handleInput(event: Event & { currentTarget: HTMLInputElement }) {
		const raw = event.currentTarget.value;
		text = raw;
		const trimmed = raw.trim();
		if (!trimmed) {
			commitValue('', false);
			syncValidity('', '');
			return;
		}
		const parsed = parseFlexibleDateInput(trimmed, $lang);
		if (parsed) {
			commitValue(parsed, false);
			syncValidity(raw, parsed);
		}
		else {
			syncValidity(raw, '');
		}
	}

	function handleBlur() {
		focused = false;
		const trimmed = text.trim();
		if (!trimmed) {
			commitValue('', true);
			text = '';
			syncValidity('', '');
			return;
		}
		const parsed = parseFlexibleDateInput(trimmed, $lang);
		if (parsed) {
			text = formatDateForDisplay(parsed, $lang);
			commitValue(parsed, true);
			syncValidity(text, parsed);
		}
		else {
			syncValidity(trimmed, '');
		}
	}

	function handlePaste(event: ClipboardEvent & { currentTarget: HTMLInputElement }) {
		const pasted = event.clipboardData?.getData('text') ?? '';
		const parsed = parseFlexibleDateInput(pasted, $lang);
		if (!parsed)
			return;
		event.preventDefault();
		text = formatDateForDisplay(parsed, $lang);
		commitValue(parsed, true);
		syncValidity(text, parsed);
	}

	function openPicker() {
		if (disabled || readonly || !pickerEl)
			return;
		if (typeof pickerEl.showPicker === 'function') {
			try {
				pickerEl.showPicker();
				return;
			}
			catch {
			// Fallback when showPicker is blocked by browser heuristics
			}
		}
		pickerEl.focus();
		pickerEl.click();
	}

	function handlePickerChange(event: Event & { currentTarget: HTMLInputElement }) {
		const next = event.currentTarget.value.trim().slice(0, 10);
		text = next ? formatDateForDisplay(next, $lang) : '';
		commitValue(next, true);
		syncValidity(text, next);
	}
</script>

<div class="relative flex items-center">
	<input
		bind:this={textEl}
		{id}
		{name}
		type="text"
		data-date-input="true"
		data-min={min}
		data-max={max}
		inputmode="numeric"
		autocomplete="off"
		{required}
		{disabled}
		{readonly}
		placeholder={effectivePlaceholder}
		value={text}
		onfocus={() => (focused = true)}
		oninput={handleInput}
		onblur={handleBlur}
		onpaste={handlePaste}
		class={cn(
			'ui-field flex h-10 w-full rounded-collection border border-input bg-background px-3 py-2 pr-9 text-sm text-foreground ring-offset-background placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:cursor-not-allowed disabled:opacity-50 aria-[invalid=true]:border-destructive aria-[invalid=true]:ring-1 aria-[invalid=true]:ring-destructive',
			className,
		)}
		{...restProps}
	/>
	<button
		type="button"
		tabindex={-1}
		disabled={disabled || readonly}
		onclick={openPicker}
		aria-label={effectivePlaceholder}
		class="absolute right-2 flex h-7 w-7 items-center justify-center rounded-md text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground disabled:pointer-events-none disabled:opacity-40"
	>
		<CalendarDays class="h-4 w-4" aria-hidden="true" />
	</button>
	<input
		bind:this={pickerEl}
		type="date"
		tabindex={-1}
		aria-hidden="true"
		{min}
		{max}
		{disabled}
		value={value ?? ''}
		onchange={handlePickerChange}
		class="pointer-events-none absolute right-2 h-0 w-0 opacity-0"
	/>
</div>
