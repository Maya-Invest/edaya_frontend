import { mapHealthProfiles, mapNoteCategory, mapPedagogicalNotes } from '$lib/api/student-360-data';
import { studentNote } from '$tests/support/openapi-fixtures';
import { SEED_SCHOOL_ID } from '@edaya/web-fixtures';
import { describe, expect, it } from 'bun:test';

const seedHealthProfiles = [
	{
		id: 'hp-s1',
		schoolId: SEED_SCHOOL_ID,
		studentId: 's1',
		bloodType: 'A+',
		allergies: 'Pollen',
		emergencyProtocols: 'Mild seasonal allergies; contact parents.',
		createdAt: '2026-02-14',
		updatedAt: '2026-02-14',
	},
	{
		id: 'hp-s3',
		schoolId: SEED_SCHOOL_ID,
		studentId: 's3',
		bloodType: 'O-',
		allergies: 'Peanuts, Shellfish',
		emergencyProtocols: 'Severe peanut allergy. Administer EpiPen and call emergency services.',
		createdAt: '2026-04-08',
		updatedAt: '2026-04-08',
	},
] as const;

const seedPedagogicalNotes = [
	studentNote({
		id: 'pn1',
		studentId: 's1',
		authorStaffId: 'st1',
		body: 'Très bonne progression en algèbre, raisonnement clair.',
		createdAt: '2026-05-12',
		updatedAt: '2026-05-12',
	}),
	studentNote({
		id: 'pn4',
		studentId: 's2',
		authorStaffId: 'st1',
		category: 'behavior',
		body: 'Bavardages réguliers en classe, vigilance demandée.',
		createdAt: '2026-05-05',
		updatedAt: '2026-05-05',
	}),
];

describe('student 360 pedagogical notes mapping', () => {
	it('maps API category enum to UI labels', () => {
		expect(mapNoteCategory('progress')).toBe('Progression');
		expect(mapNoteCategory('behavior')).toBe('Comportement');
		expect(mapNoteCategory('work')).toBe('Travail');
		expect(mapNoteCategory('encouragement')).toBe('Encouragement');
	});

	it('maps pedagogical notes from API fields', () => {
		const notes = mapPedagogicalNotes([...seedPedagogicalNotes]);

		expect(notes).toHaveLength(2);
		expect(notes.find(note => note.id === 'pn1')).toMatchObject({
			studentId: 's1',
			category: 'Progression',
			content: 'Très bonne progression en algèbre, raisonnement clair.',
		});
		expect(notes.find(note => note.id === 'pn4')).toMatchObject({
			studentId: 's2',
			category: 'Comportement',
		});
	});
});

describe('student 360 emergency info mapping', () => {
	it('maps emergency information fields from API without clinical records', () => {
		const records = mapHealthProfiles([...seedHealthProfiles]);

		expect(records.s1).toEqual({
			id: 'hp-s1',
			studentId: 's1',
			bloodType: 'A+',
			allergies: ['Pollen'],
			allergiesText: 'Pollen',
			emergencyProtocols: 'Mild seasonal allergies; contact parents.',
		});
		expect(records.s3).toEqual({
			id: 'hp-s3',
			studentId: 's3',
			bloodType: 'O-',
			allergies: ['Peanuts', 'Shellfish'],
			allergiesText: 'Peanuts, Shellfish',
			emergencyProtocols: 'Severe peanut allergy. Administer EpiPen and call emergency services.',
		});
	});
});
