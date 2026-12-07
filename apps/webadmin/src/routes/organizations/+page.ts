import type { PageLoad } from './$types';
import { resolve } from '$app/paths';
import { redirect } from '@sveltejs/kit';

export const load: PageLoad = ({ url }) => {
	const id = url.searchParams.get('detail');
	redirect(307, resolve('/tenants') + (id ? `?organization=${encodeURIComponent(id)}` : ''));
};
