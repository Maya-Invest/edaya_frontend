<script lang="ts">
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { design } from '$lib/design';
	import { onMount } from 'svelte';

	onMount(() => {
		void goto(resolve('/'), { replaceState: true });
	});
</script>
<a class={design.link} href="/">EDaya Admin</a>
