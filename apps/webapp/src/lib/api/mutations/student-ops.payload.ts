import type { components } from '$lib/api/schema';

export type StudentBloodType = NonNullable<components['schemas']['StudentHealthProfile']['bloodType']>;

/**
 * Health-profile command mapping without Svelte `$state` modules.
 * Bun tests on Linux cannot load `run-mutation.ts` / `session.svelte.ts`.
 */
export function studentHealthProfileCommand(input: {
	id?: string;
	studentId: string;
	allergies?: string | null;
	bloodType?: StudentBloodType | null;
	emergencyProtocols?: string | null;
}) {
	return {
		id: input.id ?? `shp-${input.studentId}`,
		studentId: input.studentId,
		allergies: input.allergies ?? null,
		bloodType: input.bloodType ?? null,
		emergencyProtocols: input.emergencyProtocols ?? null,
	};
}
