<script lang="ts">
	import { statusLabel } from '$lib/config/status-labels';

	const { status, label }: { status: string; label?: string } = $props();
	const tone = $derived.by(() => {
		switch (status) {
			case 'active':
			case 'approved':
			case 'succeeded':
			case 'confirmed_delivered':
			case 'completed':
			case 'resolved':
			case 'consumed':
				return 'badge-success';
			case 'failed':
			case 'denied':
			case 'dead':
			case 'urgent':
				return 'badge-error';
			case 'pending':
			case 'requested':
			case 'uncertain':
			case 'high':
			case 'suspended':
			case 'waiting-for-school':
				return 'badge-warning';
			case 'open':
			case 'in-progress':
			case 'running':
			case 'queued':
			case 'sent':
			case 'accepted_only':
				return 'badge-info';
			default:
				return 'badge-neutral';
		}
	});
</script>

<span class={['badge h-auto min-h-6 max-w-full', tone, tone !== 'badge-warning' && 'badge-soft']}>{label ?? statusLabel(status)}</span>
