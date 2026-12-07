/**
 * Replace the `[classId]` path segment in a `/classes/[classId]/...` URL while dropping
 * detail drawer IDs and modal query params so switching active class lands cleanly on the section list.
 */
export function replaceClassIdInHref(url: URL, nextClassId: string): string {
	const segments = url.pathname.split('/').filter(Boolean);
	const classesIndex = segments.indexOf('classes');
	if (classesIndex === -1 || classesIndex + 1 >= segments.length) {
		return `/classes/${encodeURIComponent(nextClassId)}/overview`;
	}
	const section = segments[classesIndex + 2] ?? 'overview';
	const nextPath = `/classes/${encodeURIComponent(nextClassId)}/${section}`;
	const nextParams = new URLSearchParams(url.searchParams);
	nextParams.delete('modal');
	nextParams.delete('target');
	nextParams.delete('returnTo');
	const query = nextParams.toString();
	return query ? `${nextPath}?${query}` : nextPath;
}
