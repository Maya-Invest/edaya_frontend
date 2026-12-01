import { AttendanceAlreadySubmittedError, justificationAnchor, lessonSessionIdOfSheet, recordAttendanceMarks } from '$lib/api/attendance-call';
import { describe, expect, it } from 'bun:test';

type Call = {
	key: string;
	version: number;
	submitted: boolean;
	entries: Array<{ studentId: string; status: 'present' | 'absent' | 'late' }>;
	records: Array<Record<string, unknown>>;
	students: Array<{ id: string; firstName: string; lastName: string }>;
};

function fakeClient(call: Call) {
	const sent: Array<{ command: string; body: Record<string, unknown> }> = [];
	const record = (command: string) => async (body: Record<string, unknown>) => {
		sent.push({ command, body });
		return {};
	};
	const client = {
		queries: { getAttendanceCall: async () => call },
		commands: {
			submitAttendance: record('submitAttendance'),
			saveAttendanceDraft: record('saveAttendanceDraft'),
			correctAttendanceMark: record('correctAttendanceMark'),
		},
	} as unknown as Parameters<typeof recordAttendanceMarks>[0];
	return { client, sent };
}

const lesson = { kind: 'lesson' as const, lessonSessionId: 'ls-1' };
const roster = [{ id: 's1', firstName: 'A', lastName: 'A' }, { id: 's2', firstName: 'B', lastName: 'B' }];
const open: Call = { key: 'lesson:ls-1', version: 3, submitted: false, entries: [], records: [], students: roster };

describe('recordAttendanceMarks', () => {
	it('submits once every pupil on the roster has a mark', async () => {
		const { client, sent } = fakeClient(open);
		await recordAttendanceMarks(client, lesson, { s1: 'present', s2: 'absent' });
		expect(sent.map(row => row.command)).toEqual(['submitAttendance']);
		expect(sent[0]!.body).toMatchObject({ expectedVersion: 3, occurrence: lesson, entries: [{ studentId: 's1', status: 'present' }, { studentId: 's2', status: 'absent' }] });
	});

	it('keeps an incomplete call as a draft, merged with marks already saved', async () => {
		const { client, sent } = fakeClient({ ...open, students: [...roster, { id: 's3', firstName: 'C', lastName: 'C' }], entries: [{ studentId: 's2', status: 'late' }] });
		await recordAttendanceMarks(client, lesson, { s1: 'absent' });
		expect(sent.map(row => row.command)).toEqual(['saveAttendanceDraft']);
		expect(sent[0]!.body.entries).toEqual([{ studentId: 's2', status: 'late' }, { studentId: 's1', status: 'absent' }]);
	});

	it('corrects only changed marks once the call is submitted', async () => {
		const submitted: Call = { ...open, submitted: true, records: [
			{ id: 'r1', studentId: 's1', status: 'present', workflowVersion: 1 },
			{ id: 'r2', studentId: 's2', status: 'absent', workflowVersion: 4 },
		] };
		const { client, sent } = fakeClient(submitted);
		await recordAttendanceMarks(client, lesson, { s1: 'present', s2: 'late' });
		expect(sent.map(row => row.command)).toEqual(['correctAttendanceMark']);
		expect(sent[0]!.body).toMatchObject({ recordId: 'r2', expectedVersion: 4, status: 'late' });
	});

	it('refuses to create a call that already exists', async () => {
		const { client, sent } = fakeClient({ ...open, submitted: true });
		await expect(recordAttendanceMarks(client, lesson, { s1: 'present' }, { newCallOnly: true })).rejects.toBeInstanceOf(AttendanceAlreadySubmittedError);
		expect(sent).toEqual([]);
	});
});

describe('sheet ids', () => {
	it('name the call a record belongs to', () => {
		expect(lessonSessionIdOfSheet('lesson:ls-1')).toBe('ls-1');
		expect(lessonSessionIdOfSheet('daily:class:2026-06-01')).toBeUndefined();
		expect(justificationAnchor('lesson:ls-1')).toEqual({ lessonSessionId: 'ls-1' });
		expect(justificationAnchor('daily:class:2026-06-01')).toEqual({ attendanceId: 'daily:class:2026-06-01' });
	});
});
