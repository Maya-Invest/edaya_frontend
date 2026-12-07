<script lang="ts">
	import type { HTMLInputAttributes } from 'svelte/elements';
	import { cn } from '$lib/utils';

	let {
		class: className,
		value = $bindable(''),
		type = 'text',
		oninput,
		...restProps
	}: HTMLInputAttributes & { value?: string } = $props();

	let inputEl = $state<HTMLInputElement | null>(null);

	$effect(() => {
		if (!inputEl || type !== 'number')
			return;
		const next = value == null ? '' : String(value);
		if (document.activeElement === inputEl) {
			if (inputEl.validity?.badInput)
				return;
			if (inputEl.value !== '' && next !== '' && Number(inputEl.value) === Number(next))
				return;
		}
		if (inputEl.value !== next)
			inputEl.value = next;
	});

	function handleNumberInput(event: Event & { currentTarget: HTMLInputElement }) {
		const el = event.currentTarget;
		if (!el.validity?.badInput)
			value = el.value;
		oninput?.(event);
	}
</script>

{#if type === 'number'}
	<input
		bind:this={inputEl}
		type="number"
		oninput={handleNumberInput}
		class={cn(
			'control-focus ui-field flex min-h-11 w-full rounded-full border border-input bg-card px-4 py-2 text-sm file:border-0 file:bg-transparent file:text-sm file:font-medium placeholder:text-muted-foreground aria-[invalid=true]:border-destructive disabled:cursor-not-allowed disabled:bg-border disabled:border-border disabled:text-muted-foreground',
			className,
		)}
		{...restProps}
	/>
{:else}
	<input
		{type}
		bind:value={() => value, (next) => {
			value = next == null ? '' : String(next);
		}}
		{oninput}
		class={cn(
			'control-focus ui-field flex min-h-11 w-full rounded-full border border-input bg-card px-4 py-2 text-sm file:border-0 file:bg-transparent file:text-sm file:font-medium placeholder:text-muted-foreground aria-[invalid=true]:border-destructive disabled:cursor-not-allowed disabled:bg-border disabled:border-border disabled:text-muted-foreground',
			className,
		)}
		{...restProps}
	/>
{/if}
