import type { components } from '$lib/api/schema';
import type { EntityVersionKey } from '$lib/entity-versions.svelte';
import {
	cachePendingInvitation,
	clearPendingInvitation,
} from '$lib/api/invitation-cache';
import { runMutation } from '$lib/api/mutations/run-mutation';
import { getBrowserSchoolClient } from '$lib/api/school-client';
import { lang } from '$lib/i18n';
import { get } from 'svelte/store';

type InvitationKind = components['schemas']['SendAccountInvitationCommand']['kind'];

function invitationVersionKeys(kind: InvitationKind): EntityVersionKey[] {
	return [kind === 'teacher' ? 'teachers' : kind === 'guardian' ? 'guardians' : 'staff'];
}

export interface InvitationDeliveryResult {
	invitationId: string;
	maskedDestination: string;
}

export async function sendAccountInvitationMutation(input: {
	kind: InvitationKind;
	targetId: string;
	contactChannel?: 'email' | 'phone';
	phoneMethod?: 'sms' | 'whatsapp';
	contactValue: string;
	successMessage?: string;
}): Promise<InvitationDeliveryResult | null> {
	const client = getBrowserSchoolClient();
	const result = await runMutation(
		() => client.commands.sendAccountInvitation({
			kind: input.kind,
			targetId: input.targetId,
			locale: get(lang),
			contactChannel: input.contactChannel ?? 'email',
			phoneMethod: input.phoneMethod,
			contactValue: input.contactValue,
		}),
		{ successMessage: input.successMessage, versionKeys: invitationVersionKeys(input.kind) },
	);

	if (!result?.invitation?.id) {
		return null;
	}

	cachePendingInvitation(input.kind, input.targetId, result.invitation.id);
	return {
		invitationId: result.invitation.id,
		maskedDestination: result.invitation.contactValue,
	};
}

export async function resendAccountInvitationMutation(input: {
	kind: InvitationKind;
	targetId: string;
	invitationId: string;
	contactChannel?: 'email' | 'phone';
	phoneMethod?: 'sms' | 'whatsapp';
	contactValue?: string;
	successMessage?: string;
}): Promise<InvitationDeliveryResult | null> {
	const client = getBrowserSchoolClient();
	const result = await runMutation(
		() => client.commands.resendAccountInvitation({ locale: get(lang), invitationId: input.invitationId, contactChannel: input.contactChannel, phoneMethod: input.phoneMethod, contactValue: input.contactValue }),
		{ successMessage: input.successMessage, versionKeys: invitationVersionKeys(input.kind) },
	);

	if (!result?.invitation?.id) {
		return null;
	}

	cachePendingInvitation(input.kind, input.targetId, result.invitation.id);
	return {
		invitationId: result.invitation.id,
		maskedDestination: result.invitation.contactValue,
	};
}

export async function revokeAccountInvitationMutation(input: {
	kind: InvitationKind;
	targetId: string;
	invitationId: string;
	successMessage?: string;
	onRequestError?: (message: string) => void;
}): Promise<boolean> {
	const client = getBrowserSchoolClient();
	const result = await runMutation(
		() => client.commands.revokeAccountInvitation({ invitationId: input.invitationId }),
		{ onRequestError: input.onRequestError, successMessage: input.successMessage, versionKeys: invitationVersionKeys(input.kind) },
	);

	if (result !== null) {
		clearPendingInvitation(input.kind, input.targetId);
	}
	return result !== null;
}
