<script lang="ts">
	import { statusLabel } from '$lib/config/status-labels';
	import { design } from '$lib/design';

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
				return design.successBadge;
			case 'failed':
			case 'denied':
			case 'dead':
			case 'urgent':
				return design.errorBadge;
			case 'pending':
			case 'requested':
			case 'uncertain':
			case 'high':
			case 'suspended':
			case 'waiting-for-school':
				return design.warningBadge;
			case 'open':
			case 'in-progress':
			case 'running':
			case 'queued':
			case 'sent':
			case 'accepted_only':
				return design.infoBadge;
			default:
				return design.neutralBadge;
		}
	});
</script>

<span data-theme="edaya-feedback" class={[design.status, tone]}>{label ?? statusLabel(status)}</span>
