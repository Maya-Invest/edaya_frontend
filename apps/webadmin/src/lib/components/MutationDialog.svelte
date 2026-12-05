<script lang="ts">
	import type { ComponentProps } from 'svelte';
	import Overlay from './Overlay.svelte';

	const props: Omit<ComponentProps<typeof Overlay>, 'placement'> = $props();
</script>

<Overlay {...props} placement="center" />
