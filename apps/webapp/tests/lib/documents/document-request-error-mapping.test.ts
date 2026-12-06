import { documentRequestErrorMessage } from '$lib/documents/request-error';
import { ApiError } from '@maya-invest/edaya-api-client';
import { describe, expect, it } from 'bun:test';

const identityTranslate = (key: string) => key;

describe('document request conflict error messages', () => {
	it('maps missing student portrait for student ID cards', () => {
		const error = new ApiError(409, { code: 'DOCUMENT_ASSET_MISSING' });
		expect(documentRequestErrorMessage(error, 'student-id-card.v1', identityTranslate)).toBe('documents.studentPhotoRequired');
		expect(documentRequestErrorMessage(error, 'schooling-certificate.v1', identityTranslate)).toBe('documents.assetMissing');
	});

	it('maps missing financial source records per finance document template', () => {
		const error = new ApiError(409, { code: 'DOCUMENT_SOURCE_MISSING' });
		expect(documentRequestErrorMessage(error, 'payment-reminder.v1', identityTranslate)).toBe('documents.noOverdueCharges');
		expect(documentRequestErrorMessage(error, 'invoice.v1', identityTranslate)).toBe('documents.noOpenCharges');
		expect(documentRequestErrorMessage(error, 'annual-transcript.v1', identityTranslate)).toBe('documents.sourceMissing');
	});
});
