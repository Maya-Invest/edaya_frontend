import { t } from '$lib/ui.svelte';

const labels: Record<string, [string, string]> = {
	'pending': ['Pending', 'En attente'],
	'consumed': ['Used', 'Utilisée'],
	'revoked': ['Revoked', 'Révoqué'],
	'expired': ['Expired', 'Expiré'],
	'queued': ['Queued', 'En file'],
	'sent': ['Sent', 'Envoyé'],
	'failed': ['Failed', 'Échoué'],
	'uncertain': ['Delivery unconfirmed', 'Envoi non confirmé'],
	'open': ['Open', 'Ouvert'],
	'in-progress': ['In progress', 'En cours'],
	'waiting-for-school': ['Waiting for school', 'En attente de l’école'],
	'resolved': ['Resolved', 'Résolu'],
	'closed': ['Closed', 'Fermé'],
	'normal': ['Normal', 'Normale'],
	'high': ['High', 'Élevée'],
	'urgent': ['Urgent', 'Urgente'],
	'requested': ['Requested', 'Demandé'],
	'approved': ['Approved', 'Approuvé'],
	'denied': ['Denied', 'Refusé'],
	'succeeded': ['Succeeded', 'Réussi'],
	'active': ['Active', 'Actif'],
	'disabled': ['Disabled', 'Désactivé'],
	'running': ['Running', 'En cours'],
	'completed': ['Completed', 'Terminé'],
	'cancelled': ['Cancelled', 'Annulé'],
};
export function statusLabel(status: string) {
	const label = labels[status];
	return label ? t(...label) : status;
}
