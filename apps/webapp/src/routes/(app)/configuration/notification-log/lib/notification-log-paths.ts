const DETAIL_PATH = /^\/configuration\/notification-log\/([^/]+)\/?$/;

export function notificationLogDetailIdFromPathname(pathname: string): string | undefined {
	const match = DETAIL_PATH.exec(pathname);
	return match?.[1] ? decodeURIComponent(match[1]) : undefined;
}
