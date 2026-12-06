import { replaceClassIdInHref } from '$lib/navigation/class-route-switch';
import { describe, expect, it } from 'bun:test';

describe('class route switching helper', () => {
	it('replaces classId segment while preserving section and dropping modal params', () => {
		const url = new URL('https://app.edaya.test/classes/class-6a/evaluations?modal=create&period=p1');
		expect(replaceClassIdInHref(url, 'class-6b')).toBe('/classes/class-6b/evaluations?period=p1');
	});

	it('strips drawer entity id when switching from a class detail route', () => {
		const url = new URL('https://app.edaya.test/classes/class-6a/timetable/evt-123?modal=create&target=evt-123');
		expect(replaceClassIdInHref(url, 'class-6c')).toBe('/classes/class-6c/timetable');
	});
});
