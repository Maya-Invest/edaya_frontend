import { readFile } from 'node:fs/promises';
import process from 'node:process';

export interface DeliveredInvitationEmail {
	inviteUrl: string;
	role: 'staff' | 'teacher' | 'guardian' | 'school-creation' | 'school-ownership';
	token: string;
}

/** The disposable recipient mailbox is injected by the local API fixture. */
export async function recipientInvitationLink(contact: string, since = 0, excludeToken?: string): Promise<DeliveredInvitationEmail> {
	const mailbox = process.env.EDAYA_TEST_OTP_FILE;
	if (!mailbox)
		throw new Error('Local recipient mailbox required');
	const deadline = Date.now() + 30000;
	while (Date.now() < deadline) {
		const contents = await readFile(mailbox, 'utf8').catch((error: NodeJS.ErrnoException) => {
			if (error.code === 'ENOENT')
				return '';
			throw error;
		});
		const rows = contents.split('\n').filter(Boolean).map(line => JSON.parse(line));
		const match = rows.findLast(row => row.channel === 'invitation_email' && row.destination === contact && row.deliveredAt >= since && typeof row.token === 'string' && (!excludeToken || row.token !== excludeToken));
		if (match) {
			return {
				inviteUrl: match.inviteUrl,
				role: match.role,
				token: match.token,
			};
		}
		await new Promise(resolve => setTimeout(resolve, 100));
	}
	throw new Error('Invitation was not delivered to the local recipient mailbox');
}

export async function recipientInvitationCode(contact: string, since = 0, excludeToken?: string): Promise<string> {
	return (await recipientInvitationLink(contact, since, excludeToken)).token;
}
