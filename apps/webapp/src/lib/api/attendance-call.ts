import type { components } from '$lib/api/schema';
import type { getBrowserSchoolClient } from '$lib/api/school-client';

type SchoolClient = ReturnType<typeof getBrowserSchoolClient>;
type AttendanceCall = components['schemas']['AttendanceCallResponse'];

export type AttendanceMarkStatus = 'present' | 'absent' | 'late';

/** What an attendance call is attached to: one lesson, or one class on one calendar day (`YYYY-MM-DD`). */
export type AttendanceOccurrence
	= | { kind: 'lesson'; lessonSessionId: string }
		| { kind: 'daily'; classGroupId: string; date: string };

/** Sheet ids are deterministic: `lesson:<lessonSessionId>` and `daily:<classGroupId>:<YYYY-MM-DD>`. */
export function lessonAttendanceSheetId(lessonSessionId: string): string {
	return `lesson:${lessonSessionId}`;
}

/** The lesson a record belongs to, read from its sheet id; daily calls have none. */
export function lessonSessionIdOfSheet(sheetId: string): string | undefined {
	return sheetId.startsWith('lesson:') ? sheetId.slice('lesson:'.length) : undefined;
}

export function dailyAttendanceSheetId(classGroupId: string, date: string): string {
	return `daily:${classGroupId}:${date}`;
}

/** Justification commands still name the call the way records used to: a lesson id or a daily sheet id. */
export function justificationAnchor(sheetId: string): { lessonSessionId: string } | { attendanceId: string } {
	return sheetId.startsWith('lesson:')
		? { lessonSessionId: sheetId.slice('lesson:'.length) }
		: { attendanceId: sheetId };
}

export class AttendanceAlreadySubmittedError extends Error {
	constructor() {
		super('ATTENDANCE_ALREADY_SUBMITTED');
		this.name = 'AttendanceAlreadySubmittedError';
	}
}

interface OfficialMark {
	id: string;
	studentId: string;
	status: AttendanceMarkStatus;
	workflowVersion: number;
}

function officialMarks(call: AttendanceCall): OfficialMark[] {
	return call.records as unknown as OfficialMark[];
}

/**
 * Records marks on one attendance call with the shared commands.
 *
 * Before the call is submitted, the marks join its draft, and the call is submitted as soon as every pupil
 * on the roster has a mark. After submission, each changed mark is corrected one by one (`correctAttendanceMark`
 * needs the attendance validation permission; without it the server refuses and the caller shows the error).
 * `newCallOnly` refuses a call that was already submitted, for flows that create a call.
 */
export async function recordAttendanceMarks(
	client: SchoolClient,
	occurrence: AttendanceOccurrence,
	marks: Readonly<Record<string, AttendanceMarkStatus>>,
	options: { newCallOnly?: boolean } = {},
): Promise<void> {
	const call = await client.queries.getAttendanceCall({ occurrence });
	if (call.submitted) {
		if (options.newCallOnly)
			throw new AttendanceAlreadySubmittedError();
		const official = officialMarks(call);
		for (const [studentId, status] of Object.entries(marks)) {
			const mark = official.find(row => row.studentId === studentId);
			if (!mark)
				throw new Error('ATTENDANCE_STUDENT_NOT_ON_CALL');
			if (mark.status === status)
				continue;
			await client.commands.correctAttendanceMark({ requestId: crypto.randomUUID(), recordId: mark.id, expectedVersion: mark.workflowVersion, status });
		}
		return;
	}
	const entries = new Map<string, AttendanceMarkStatus>(call.entries.map(entry => [entry.studentId, entry.status]));
	for (const [studentId, status] of Object.entries(marks))
		entries.set(studentId, status);
	const command = {
		requestId: crypto.randomUUID(),
		expectedVersion: call.version,
		occurrence,
		entries: [...entries].map(([studentId, status]) => ({ studentId, status })),
	};
	if (call.students.length > 0 && call.students.every(student => entries.has(student.id)))
		await client.commands.submitAttendance(command);
	else
		await client.commands.saveAttendanceDraft(command);
}
