<script lang="ts">
	import { resolve } from '$app/paths';
	import { t } from '$lib/i18n';
	import SecuritySettings from '$lib/smart-components/account-security/SecuritySettings.svelte';
</script>
<SecuritySettings />

<a class="block p-4 text-center text-primary underline" href={resolve('/support')}>{$t('school.support')}</a>
