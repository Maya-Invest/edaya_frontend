import type { ClassNode, GradeLevel, HierarchyGroup } from '$lib/types/school';
import { sortGradeLevels } from '$lib/academic/grade-level-sort';

/** Regroupe les classes par cycle, ordonnées selon les niveaux (Collège puis Lycée). */
export function buildClassHierarchy(
	classList: ClassNode[],
	gradeLevelList: GradeLevel[],
): HierarchyGroup[] {
	const sortedLevels = sortGradeLevels(gradeLevelList);
	const knownLevelIds = new Set(sortedLevels.map(gl => gl.id));
	const cycles: string[] = [];
	for (const gl of sortedLevels) {
		if (!cycles.includes(gl.cycle)) {
			cycles.push(gl.cycle);
		}
	}
	const groups: HierarchyGroup[] = cycles.map(cycle => ({
		level: cycle,
		classes: sortedLevels
			.filter(gl => gl.cycle === cycle)
			.flatMap(gl => classList.filter(c => c.gradeLevelId === gl.id)),
	}));
	const unmatched = classList.filter(c => !knownLevelIds.has(c.gradeLevelId));
	if (unmatched.length > 0) {
		groups.push({ level: '', classes: unmatched });
	}
	return groups;
}
