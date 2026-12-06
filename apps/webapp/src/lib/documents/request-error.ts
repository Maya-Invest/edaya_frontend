import type { DocumentTemplateKey } from '$lib/api/documents-types';
import { mutationErrorMessage } from '$lib/api/mutations/execute-mutation';
import { ApiError } from '@maya-invest/edaya-api-client';

export function documentRequestErrorMessage(error: unknown, templateKey: DocumentTemplateKey, translate: (key: string) => string): string {
	if (error instanceof ApiError && error.body && typeof error.body === 'object' && 'code' in error.body) {
		const code = error.body.code;
		if (code === 'DOCUMENT_TIMETABLE_EMPTY') {
			if (templateKey === 'teacher-timetable.v1')
				return translate('documents.teacherTimetableEmpty');
			if (templateKey === 'class-timetable.v1')
				return translate('documents.classTimetableEmpty');
		}
		if (code === 'DOCUMENT_ASSET_MISSING') {
			if (templateKey === 'student-id-card.v1')
				return translate('documents.studentPhotoRequired');
			return translate('documents.assetMissing');
		}
		if (code === 'DOCUMENT_SOURCE_MISSING') {
			if (templateKey === 'payment-reminder.v1')
				return translate('documents.noOverdueCharges');
			if (templateKey === 'invoice.v1')
				return translate('documents.noOpenCharges');
			return translate('documents.sourceMissing');
		}
	}
	return mutationErrorMessage(error, undefined, translate);
}
