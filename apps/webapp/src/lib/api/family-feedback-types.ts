export const FAMILY_FEEDBACK_STATUSES = [
	'draft',
	'scheduled',
	'open',
	'closed',
	'published',
	'archived',
	'cancelled',
] as const;

export type FamilyFeedbackCampaignStatus = (typeof FAMILY_FEEDBACK_STATUSES)[number];

export interface FamilyFeedbackQuestion {
	id: string;
	label: string;
	description?: string;
	order: number;
}

export interface FamilyFeedbackTemplate {
	id: string;
	title: string;
	description?: string;
	questions: FamilyFeedbackQuestion[];
	allowComment: boolean;
	isDefault: boolean;
	archivedAt?: string;
	createdAt: string;
	updatedAt: string;
}

export interface FamilyFeedbackTemplateSnapshot {
	templateId: string;
	title: string;
	description?: string;
	allowComment: boolean;
	questions: FamilyFeedbackQuestion[];
}

export interface FamilyFeedbackTarget {
	id: string;
	campaignId: string;
	classGroupId: string;
	classSubjectId: string;
	teacherAssignmentId: string;
	teacherId: string;
	subjectId: string;
	classNameSnapshot: string;
	subjectNameSnapshot: string;
	teacherNameSnapshot: string;
	themeDraft?: string;
	eligibleSlotCount: number;
	completedSlotCount: number;
	commentCount: number;
	hasSnapshot: boolean;
	canModerate: boolean;
}

export interface FamilyFeedbackCampaign {
	id: string;
	title: string;
	status: FamilyFeedbackCampaignStatus;
	academicYearId: string;
	academicPeriodId?: string;
	templateId: string;
	templateTitle: string;
	allowComment: boolean;
	classGroupIds: string[];
	classCount: number;
	targetCount: number;
	eligibleSlotCount: number;
	completedSlotCount: number;
	opensAt?: string;
	closesAt?: string;
	openedAt?: string;
	closedAt?: string;
	cancelledAt?: string;
	publishedAt?: string;
	archivedAt?: string;
	answersPurgedAt?: string;
	createdAt?: string;
	updatedAt?: string;
}

export interface FamilyFeedbackCampaignDetail extends FamilyFeedbackCampaign {
	templateSnapshot?: FamilyFeedbackTemplateSnapshot;
	template?: FamilyFeedbackTemplate;
	targets: FamilyFeedbackTarget[];
}

export interface FamilyFeedbackAudienceWarning {
	code: 'UNASSIGNED_CLASS_SUBJECT';
	classGroupId: string;
	className: string;
	classSubjectId: string;
	subjectName: string;
}

export interface FamilyFeedbackAudiencePreview {
	campaignId: string;
	classCount: number;
	targetCount: number;
	eligibleStudentCount: number;
	eligibleSlotCount: number;
	completedSlotCount: number;
	warnings: FamilyFeedbackAudienceWarning[];
	blockers: string[];
}

export interface FamilyFeedbackComment {
	id: string;
	comment: string;
	createdAt: string;
}

export interface FamilyFeedbackQuestionAggregate {
	questionId: string;
	questionLabel: string;
	suppressed: boolean;
	nScored: number;
	nCannotAssess: number;
	distribution: {
		1: number;
		2: number;
		3: number;
		4: number;
		5: number;
	};
}

export interface FamilyFeedbackTargetAggregate {
	targetId: string;
	classGroupId: string;
	classSubjectId: string;
	teacherId: string;
	subjectId: string;
	className: string;
	subjectName: string;
	teacherName: string;
	eligibleSlotCount: number;
	completedSlotCount: number;
	responseRate: number;
	overallSuppressed: boolean;
	questions: FamilyFeedbackQuestionAggregate[];
	themes?: string;
}

export interface FamilyFeedbackAggregate {
	campaignId: string;
	status: string;
	allowComment: boolean;
	targets: FamilyFeedbackTargetAggregate[];
}

export interface StaffFeedbackTemplateOption {
	id: string;
	title: string;
	description: string | null;
	questionCount: number;
	allowComment: boolean;
	isDefault: boolean;
}

export interface StaffFeedbackClassGroupOption {
	id: string;
	name: string;
	gradeLevelId: string | null;
	subjectTeacherCount: number;
	activeStudentCount: number;
}

export interface StaffFeedbackOptions {
	templates: StaffFeedbackTemplateOption[];
	classGroups: StaffFeedbackClassGroupOption[];
}

export interface StaffFeedbackTeacherTarget {
	targetId: string;
	campaignId: string;
	campaignTitle: string;
	campaignStatus: FamilyFeedbackCampaignStatus;
	academicYearId: string;
	academicPeriodId?: string;
	classGroupId: string;
	classSubjectId: string;
	className: string;
	subjectName: string;
	teacherName: string;
	eligibleSlotCount: number;
	completedSlotCount: number;
	responseRate: number | null;
	overallSuppressed: boolean | null;
	themes?: string;
	opensAt?: string;
	closesAt?: string;
	publishedAt?: string;
}

export function isFamilyFeedbackStatus(value: string): value is FamilyFeedbackCampaignStatus {
	return (FAMILY_FEEDBACK_STATUSES as readonly string[]).includes(value);
}

function optionalString(value: unknown): string | undefined {
	return typeof value === 'string' && value.length > 0 ? value : undefined;
}

function asNumber(value: unknown, fallback = 0): number {
	return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

export function mapFamilyFeedbackQuestion(row: Record<string, unknown>, index = 0): FamilyFeedbackQuestion {
	return {
		id: String(row.id ?? `q-${index + 1}`),
		label: String(row.label ?? ''),
		description: optionalString(row.description),
		order: asNumber(row.order, index + 1),
	};
}

export function mapFamilyFeedbackTemplate(row: Record<string, unknown>): FamilyFeedbackTemplate {
	const rawQuestions = Array.isArray(row.questions) ? row.questions : [];
	return {
		id: String(row.id ?? ''),
		title: String(row.title ?? ''),
		description: optionalString(row.description),
		questions: rawQuestions
			.filter((entry): entry is Record<string, unknown> => Boolean(entry) && typeof entry === 'object')
			.map((entry, index) => mapFamilyFeedbackQuestion(entry, index))
			.sort((a, b) => a.order - b.order),
		allowComment: Boolean(row.allowComment),
		isDefault: Boolean(row.isDefault),
		archivedAt: optionalString(row.archivedAt),
		createdAt: String(row.createdAt ?? ''),
		updatedAt: String(row.updatedAt ?? ''),
	};
}

export function mapFamilyFeedbackTemplateSnapshot(row: Record<string, unknown>): FamilyFeedbackTemplateSnapshot {
	const rawQuestions = Array.isArray(row.questions) ? row.questions : [];
	return {
		templateId: String(row.templateId ?? ''),
		title: String(row.title ?? ''),
		description: optionalString(row.description),
		allowComment: Boolean(row.allowComment),
		questions: rawQuestions
			.filter((entry): entry is Record<string, unknown> => Boolean(entry) && typeof entry === 'object')
			.map((entry, index) => mapFamilyFeedbackQuestion(entry, index))
			.sort((a, b) => a.order - b.order),
	};
}

export function mapFamilyFeedbackTarget(row: Record<string, unknown>): FamilyFeedbackTarget {
	return {
		id: String(row.id ?? ''),
		campaignId: String(row.campaignId ?? ''),
		classGroupId: String(row.classGroupId ?? ''),
		classSubjectId: String(row.classSubjectId ?? ''),
		teacherAssignmentId: String(row.teacherAssignmentId ?? ''),
		teacherId: String(row.teacherId ?? ''),
		subjectId: String(row.subjectId ?? ''),
		classNameSnapshot: String(row.classNameSnapshot ?? row.className ?? ''),
		subjectNameSnapshot: String(row.subjectNameSnapshot ?? row.subjectName ?? ''),
		teacherNameSnapshot: String(row.teacherNameSnapshot ?? row.teacherName ?? ''),
		themeDraft: optionalString(row.themeDraft),
		eligibleSlotCount: asNumber(row.eligibleSlotCount),
		completedSlotCount: asNumber(row.completedSlotCount),
		commentCount: asNumber(row.commentCount),
		hasSnapshot: Boolean(row.hasSnapshot),
		canModerate: row.canModerate === undefined ? true : Boolean(row.canModerate),
	};
}

export function mapFamilyFeedbackCampaign(row: Record<string, unknown>): FamilyFeedbackCampaign {
	const status = typeof row.status === 'string' && isFamilyFeedbackStatus(row.status)
		? row.status
		: 'draft';
	const classGroupIds = Array.isArray(row.classGroupIds)
		? row.classGroupIds.filter((id): id is string => typeof id === 'string' && id.length > 0)
		: [];
	return {
		id: String(row.id ?? ''),
		title: String(row.title ?? ''),
		status,
		academicYearId: String(row.academicYearId ?? ''),
		academicPeriodId: optionalString(row.academicPeriodId),
		templateId: String(row.templateId ?? ''),
		templateTitle: String(row.templateTitle ?? ''),
		allowComment: Boolean(row.allowComment),
		classGroupIds,
		classCount: asNumber(row.classCount, classGroupIds.length),
		targetCount: asNumber(row.targetCount),
		eligibleSlotCount: asNumber(row.eligibleSlotCount),
		completedSlotCount: asNumber(row.completedSlotCount),
		opensAt: optionalString(row.opensAt),
		closesAt: optionalString(row.closesAt),
		openedAt: optionalString(row.openedAt),
		closedAt: optionalString(row.closedAt),
		cancelledAt: optionalString(row.cancelledAt),
		publishedAt: optionalString(row.publishedAt),
		archivedAt: optionalString(row.archivedAt),
		answersPurgedAt: optionalString(row.answersPurgedAt),
		createdAt: optionalString(row.createdAt),
		updatedAt: optionalString(row.updatedAt),
	};
}

export function mapFamilyFeedbackCampaignDetail(row: Record<string, unknown>): FamilyFeedbackCampaignDetail {
	const base = mapFamilyFeedbackCampaign(row);
	const rawTargets = Array.isArray(row.targets) ? row.targets : [];
	const templateSnapshot = row.templateSnapshot && typeof row.templateSnapshot === 'object'
		? mapFamilyFeedbackTemplateSnapshot(row.templateSnapshot as Record<string, unknown>)
		: undefined;
	const template = row.template && typeof row.template === 'object'
		? mapFamilyFeedbackTemplate(row.template as Record<string, unknown>)
		: undefined;
	return {
		...base,
		templateSnapshot,
		template,
		targets: rawTargets
			.filter((entry): entry is Record<string, unknown> => Boolean(entry) && typeof entry === 'object')
			.map(mapFamilyFeedbackTarget),
	};
}

export function mapStaffFeedbackTeacherTarget(row: Record<string, unknown>): StaffFeedbackTeacherTarget {
	const status = typeof row.campaignStatus === 'string' && isFamilyFeedbackStatus(row.campaignStatus)
		? row.campaignStatus
		: 'draft';
	return {
		targetId: String(row.targetId ?? ''),
		campaignId: String(row.campaignId ?? ''),
		campaignTitle: String(row.campaignTitle ?? ''),
		campaignStatus: status,
		academicYearId: String(row.academicYearId ?? ''),
		academicPeriodId: optionalString(row.academicPeriodId),
		classGroupId: String(row.classGroupId ?? ''),
		classSubjectId: String(row.classSubjectId ?? ''),
		className: String(row.className ?? ''),
		subjectName: String(row.subjectName ?? ''),
		teacherName: String(row.teacherName ?? ''),
		eligibleSlotCount: asNumber(row.eligibleSlotCount),
		completedSlotCount: asNumber(row.completedSlotCount),
		responseRate: typeof row.responseRate === 'number' ? row.responseRate : null,
		overallSuppressed: typeof row.overallSuppressed === 'boolean' ? row.overallSuppressed : null,
		themes: optionalString(row.themes),
		opensAt: optionalString(row.opensAt),
		closesAt: optionalString(row.closesAt),
		publishedAt: optionalString(row.publishedAt),
	};
}
