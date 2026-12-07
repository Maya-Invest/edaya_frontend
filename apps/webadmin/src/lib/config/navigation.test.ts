import type { PlatformMe } from '../auth/platform-session';
import { describe, expect, it } from 'bun:test';
import { navItems, visibleNavigation } from './navigation';

const me: PlatformMe = {
	kind: 'platform',
	actorId: 'operator',
	subjectId: 'subject',
	email: 'operator@example.test',
	assuranceLevel: 'verified',
	permissions: ['PLATFORM_USER_READ'],
};
describe('platform navigation', () => {
	it('shows only authorized implemented surfaces', () => {
		expect(visibleNavigation(me).map(item => item.href)).toEqual([
			'/',
			'/users',
			'/account',
		]);
		expect(
			visibleNavigation({
				...me,
				permissions: ['PLATFORM_NOTIFICATION_LOG_READ'],
			}).map(item => item.href),
		).toEqual(['/', '/operations', '/account']);
	});
	it('does not advertise billing or blocked Spark controls', () => {
		expect(
			navItems.some(item =>
				['/billing', '/spark'].includes(item.href),
			),
		).toBe(false);
	});
});
