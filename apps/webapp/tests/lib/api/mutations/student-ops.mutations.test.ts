import { describe, expect, it } from 'bun:test';
import { studentHealthProfileCommand } from '$lib/api/mutations/student-ops.payload';

describe('studentHealthProfileCommand', () => {
	it('sends only emergency information fields and omits timestamps', () => {
		const payload = studentHealthProfileCommand({
			id: 'shp-s1',
			studentId: 's1',
			bloodType: 'A+',
			allergies: 'Pollen',
			emergencyProtocols: 'Call parents and administer EpiPen if needed',
		});

		expect(payload).toEqual({
			id: 'shp-s1',
			studentId: 's1',
			bloodType: 'A+',
			allergies: 'Pollen',
			emergencyProtocols: 'Call parents and administer EpiPen if needed',
		});
		expect(payload).not.toHaveProperty('updatedAt');
		expect(payload).not.toHaveProperty('createdAt');
		expect(payload).not.toHaveProperty('medicalConditions');
		expect(payload).not.toHaveProperty('medications');
		expect(payload).not.toHaveProperty('clinicalNotes');
		expect(payload).not.toHaveProperty('lastVisit');
	});

	it('derives the default health profile id and defaults omitted fields to null', () => {
		expect(studentHealthProfileCommand({
			studentId: 's2',
		})).toEqual({
			id: 'shp-s2',
			studentId: 's2',
			bloodType: null,
			allergies: null,
			emergencyProtocols: null,
		});
	});
});
