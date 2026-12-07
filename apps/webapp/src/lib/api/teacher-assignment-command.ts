import type { components } from '$lib/api/schema';

type TeacherAssignment = components['schemas']['TeacherAssignment'];
type AssignTeacherCommand = components['schemas']['AssignTeacherCommand'];

/** `assignTeacher` creates or updates an assignment; the server owns its timestamps. */
export function assignTeacherCommand(assignment: TeacherAssignment): AssignTeacherCommand {
	const { createdAt: _createdAt, updatedAt: _updatedAt, ...command } = assignment;
	return command;
}
