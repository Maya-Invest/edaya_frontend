<script lang="ts">
	import type { createSchoolsState } from './state.svelte';
	import { page } from '$app/state';
	import { can } from '$lib/auth/platform-session';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { statusLabel } from '$lib/config/status-labels';
	import { t } from '$lib/ui.svelte';
	import ChevronLeft from 'lucide-svelte/icons/chevron-left';
	import ChevronRight from 'lucide-svelte/icons/chevron-right';
	import CheckCircle2 from 'lucide-svelte/icons/circle-check';
	import CircleDashed from 'lucide-svelte/icons/circle-dashed';
	import GraduationCap from 'lucide-svelte/icons/graduation-cap';
	import Pencil from 'lucide-svelte/icons/pencil';
	import RefreshCw from 'lucide-svelte/icons/refresh-cw';
	import DirectoryFilters from './DirectoryFilters.svelte';

	const { directory, groups }: { directory: ReturnType<typeof createSchoolsState>; groups: boolean }
		= $props();
	const schools = $derived(directory.tab === 'schools');
	const list = $derived(schools ? directory.schools : directory.invitations);
	const me = $derived(list.admission.me);
	const manage = $derived(can(me, 'PLATFORM_SCHOOL_MANAGE'));
	const organization = $derived(page.url.searchParams.get('organization'));
	const hasNext = $derived(
		list.total === undefined ? list.rows.length === 25 : list.offset + list.rows.length < list.total,
	);
	function groupName(id: string | null) {
		if (!id)
			return t('Unassigned', 'Sans organisation');
		return directory.organizations.find(row => row.id === id)?.name ?? id;
	}
	const title = $derived(
		!schools
			? t('Creation invitations', 'Invitations de création')
			: organization === null
			? t('All schools', 'Toutes les écoles')
			: groupName(organization),
	);
</script>

<section data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5 flex-1 @container" aria-label={title}>
	<header class="flex flex-wrap items-center gap-2">
		<h2 class="card-title font-heading">{title}</h2>
		{#if list.total !== undefined}<span class="badge badge-soft badge-primary" aria-live="polite">
			{list.total.toLocaleString(t('en', 'fr'))}
		</span>{/if}
		<button
			class="btn btn-ghost btn-sm btn-square ml-auto"
			title={t('Refresh', 'Actualiser')}
			aria-label={t('Refresh', 'Actualiser')}
			disabled={list.loading}
			onclick={list.refresh}
		>
			<RefreshCw size={17} aria-hidden="true" />
		</button>
	</header>
	<DirectoryFilters {schools} />
	{#if list.loading || list.error || !list.rows.length}
		<div>
			<ListStatus
				allowed={list.allowed}
				loading={list.loading}
				error={list.error}
				empty={!list.rows.length}
				retry={list.refresh}
			/>
		</div>
	{:else if schools}
		<table class="table block w-full table-fixed @2xl:table" aria-label={title}>
			<thead class="sr-only @2xl:not-sr-only">
				<tr>
					<th class="fieldset-legend table-cell w-2/5">{t('School', 'École')}</th>
					<th class="fieldset-legend table-cell">{t('Access', 'Accès')}</th>
					<th class="fieldset-legend table-cell">{t('Onboarding', 'Configuration')}</th>
					{#if manage}<th class="fieldset-legend table-cell"><span class="sr-only">{t('Actions', 'Actions')}</span></th>{/if}
				</tr>
			</thead>
			<tbody class="block @2xl:table-row-group">
				{#each directory.schools.rows as school (school.id)}
					<tr class="block py-2 @2xl:table-row">
						<RecordCell label={t('School', 'École')}>
							<button
								class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-ghost justify-start"
								onclick={() => directory.schools.select(school.id)}
								title={t('View school details', 'Consulter la fiche de l’école')}
							>
								<span class="badge badge-soft badge-info badge-lg shrink-0">
									<GraduationCap size={20} aria-hidden="true" />
								</span>
								<span>
									<strong>{school.name}</strong>
									<small class="block">
										{[
											[school.city, school.country].filter(Boolean).join(', '),
											groups && organization === null ? groupName(school.policy.organizationId) : '',
										]
											.filter(Boolean)
											.join(' · ')}
									</small>
								</span>
							</button>
						</RecordCell>
						<RecordCell label={t('Access', 'Accès')}>
							<StatusBadge
								status={school.policy.active ? 'active' : 'suspended'}
								label={school.policy.active ? t('Active', 'Actif') : t('Suspended', 'Suspendu')}
							/>
						</RecordCell>
						<RecordCell label={t('Onboarding', 'Configuration')}>
							<span class="inline-flex items-center gap-1" title={t('Onboarding', 'Configuration')}>
								{#if school.onboardingCompleted}<CheckCircle2
									size={16}
									aria-hidden="true"
								/>{:else}<CircleDashed size={16} aria-hidden="true" />{/if}

								{school.onboardingCompleted ? t('Completed', 'Terminée') : t('In progress', 'En cours')}
							</span>
						</RecordCell>
						{#if manage}<RecordCell label={t('Actions', 'Actions')} actions>
							<button
								class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-outline"
								aria-label={`${t('Manage access', 'Gérer l’accès')} · ${school.name}`}
								title={t('Manage access', 'Gérer l’accès')}
								onclick={() => directory.edit(school)}
							>
								<Pencil size={15} aria-hidden="true" />
								<span>{t('Manage', 'Gérer')}</span>
							</button>
						</RecordCell>{/if}
					</tr>
				{/each}
			</tbody>
		</table>
	{:else}
		<table class="table block w-full table-fixed @2xl:table" aria-label={title}>
			<thead class="sr-only @2xl:not-sr-only">
				<tr>
					<th class="fieldset-legend table-cell">{t('Recipient', 'Destinataire')}</th>
					<th class="fieldset-legend table-cell">{t('Status', 'État')}</th>
					<th class="fieldset-legend table-cell">{t('Email delivery', 'Envoi du courriel')}</th>
					<th class="fieldset-legend table-cell">{t('Expires', 'Expiration')}</th>
					<th class="fieldset-legend table-cell"><span class="sr-only">{t('Actions', 'Actions')}</span></th>
				</tr>
			</thead>
			<tbody class="block @2xl:table-row-group">
				{#each directory.invitations.rows as invitation (invitation.id)}
					<tr class="block py-2 @2xl:table-row">
						<RecordCell label={t('Recipient', 'Destinataire')}>
							<button
								class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-ghost justify-start"
								onclick={() => directory.invitations.select(invitation.id)}
							>
								<strong>{invitation.email}</strong>
							</button>
						</RecordCell>
						<RecordCell label={t('Status', 'État')}>
							<StatusBadge
								status={invitation.expired ? 'expired' : invitation.status}
								label={invitation.expired ? t('Expired', 'Expirée') : statusLabel(invitation.status)}
							/>
						</RecordCell>
						<RecordCell label={t('Email delivery', 'Envoi du courriel')}>
							<StatusBadge status={invitation.delivery} />
						</RecordCell>
						<RecordCell label={t('Expires', 'Expiration')}>
							{new Date(invitation.expiresAt).toLocaleDateString(t('en', 'fr'))}
						</RecordCell>
						<RecordCell label={t('Actions', 'Actions')} actions>
							{#if invitation.status === 'pending' && can(me, 'PLATFORM_INVITATION_MANAGE')}
								<button
									class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-outline"
									onclick={() => directory.act(invitation, 'resend')}
								>
									{t('Resend', 'Renvoyer')}
								</button>
								<button
									class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-outline btn-error btn-soft"
									onclick={() => directory.act(invitation, 'revoke')}
								>
									{t('Revoke', 'Révoquer')}
								</button>
							{/if}
						</RecordCell>
					</tr>
				{/each}
			</tbody>
		</table>
	{/if}
	{#if !list.loading && !list.error && (list.offset || hasNext)}
		<footer class="flex items-center justify-end gap-2">
			{#if list.rows.length}<small class="block">
				{list.offset + 1}–{list.offset + list.rows.length}{list.total !== undefined
					? ` / ${list.total}`
					: ''}
			</small>{/if}
			<button
				class="btn h-auto min-h-10 max-w-full py-2"
				disabled={!list.offset}
				onclick={() => list.paginate(-1)}
				aria-label={t('Previous', 'Précédent')}
			>
				<ChevronLeft size={17} />
			</button>
			<button
				class="btn h-auto min-h-10 max-w-full py-2"
				disabled={!hasNext}
				onclick={() => list.paginate(1)}
				aria-label={t('Next', 'Suivant')}
			>
				<ChevronRight size={17} />
			</button>
		</footer>
	{/if}
</section>
