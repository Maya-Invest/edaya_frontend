import type { PageLoad } from './$types';
import { redirect } from '@sveltejs/kit';

export const prerender = false;

/**
 * WhatsApp invitation buttons are approved by Meta as `/account_linking/{{1}}`, with
 * `{{1}}` = `{role}/{token}`. Hosting redirects these server-side (`static/_redirects`);
 * this keeps the same behavior where that file does not apply, such as local dev.
 */
export const load: PageLoad = ({ params }) => {
	redirect(307, `/invite/${encodeURIComponent(params.role)}/${encodeURIComponent(params.token)}`);
};
