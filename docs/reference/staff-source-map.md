# Staff source map

Regenerate from the mobile root with `python3 apps/staff/tool/review.py --report docs/reference/staff-source-map.md`.
Use the [pre-port decisions](staff-pre-port.md) alongside this index. Each row is a source directory, including loaders and redirects. Route groups in parentheses do not appear in the browser URL.

The scan assigns direct Rust calls and potential field or overlay issues to the nearest page directory. A dash means no local match. Shared layouts, services, indirect calls, duplicate content, grants and visible behavior require separate review. A flag can also be an appropriate temporary lock on an editor.

| Route directory | Entry points | Local Rust operations | Inspect before porting |
|---|---|---|---|
| `(app)/account/inbox/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/inbox/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/account/notifications` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/notifications/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/attendance` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%2Bpage.svelte) | — | [AttendanceCreateModal.svelte L74](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/components/AttendanceCreateModal.svelte#L74) |
| `(app)/classes/[classId]/attendance/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/evaluations` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Bpage.svelte) | `approveAssessmentMarksCorrection`, `completeAssessment`, `createAssessment`, `getAssessmentMarksReview`, `recordAssessmentResult`, `rejectAssessmentMarksCorrection`, `removeAssessment`, `requestAssessmentMarksCorrection`, `submitAssessmentMarks`, `updateAssessment`, `withdrawAssessmentMarksCorrection` | — |
| `(app)/classes/[classId]/evaluations/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%2Bpage.ts) | — | [EvaluationGradingTask.svelte L187](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/components/EvaluationGradingTask.svelte#L187) |
| `(app)/classes/[classId]/evaluations/[[id]]/(tabs)/details` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%28tabs%29/details/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/evaluations/[[id]]/(tabs)/grading` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%28tabs%29/grading/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/homework/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/homework/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/report-cards` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%2Bpage.svelte) | `getClassReportRoster` | — |
| `(app)/classes/[classId]/report-cards/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/attendance` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/attendance/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/documents` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/enrollments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/enrollments/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/finances` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/finances/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/grades` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/grades/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/incidents` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/incidents/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/profile` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/students/[[id]]/(tabs)/report-card` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/report-card/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/subjects/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/subjects/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/teaching` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Bpage.svelte) | `setClassSubjectOffered` | — |
| `(app)/classes/[classId]/teaching/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/teaching/[[id]]/(tabs)/logbook` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/logbook/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/teaching/[[id]]/(tabs)/progression` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/progression/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/teaching/[[id]]/(tabs)/students` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/students/%2Bpage.svelte) | `getClassSubjectRoster` | — |
| `(app)/classes/[classId]/timetable` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Bpage.svelte) | `createSchedule`, `getClassRosterMemberIds`, `getClassTimetableWorkspace`, `materializeSchedule` | [ClassTimetableCalendar.svelte L306](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/components/ClassTimetableCalendar.svelte#L306) |
| `(app)/classes/[classId]/timetable/[id]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Bpage.ts) | — | — |
| `(app)/classes/[classId]/timetable/[id]/(tabs)/attendance` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/attendance/%2Bpage.svelte) | — | [SessionAttendanceTask.svelte L105](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/attendance/components/SessionAttendanceTask.svelte#L105) |
| `(app)/classes/[classId]/timetable/[id]/(tabs)/details` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/details/%2Bpage.svelte) | — | — |
| `(app)/classes/[classId]/timetable/[id]/(tabs)/logbook` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/logbook/%2Bpage.svelte) | `getTeacherWorkflowState`, `requestTeacherCorrection`, `reviseTeacherCorrection`, `saveTeacherLogbook`, `validateTeacherLogbook` | — |
| `(app)/configuration` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Bpage.ts) | `configurePermissionProfile`, `getNotificationDeliveryInspection`, `listNotificationDeliveries` | — |
| `(app)/configuration/academic` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/academic/%2Bpage.svelte) | `archiveAcademicYear`, `createAcademicPeriod`, `createAcademicYear`, `publishAcademicPeriod`, `publishAcademicYear` | [AcademicRecordMenu.svelte L36](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/academic/components/AcademicRecordMenu.svelte#L36) |
| `(app)/configuration/classes/[...path]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/classes/%5B...path%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/family-feedback-templates` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/family-feedback-templates/%2Bpage.svelte) | — | — |
| `(app)/configuration/grade-levels/[...path]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-levels/%5B...path%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/grade-scales` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-scales/%2Bpage.svelte) | `configureGradeScale` | [GradeScaleFormModal.svelte L59](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-scales/components/GradeScaleFormModal.svelte#L59) |
| `(app)/configuration/notification-log/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/configuration/notifications` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%2Bpage.svelte) | `getNotificationTemplatePreview`, `getSchoolMessagingMethods`, `getSchoolNotificationConfiguration`, `updateSchoolNotificationConfiguration` | — |
| `(app)/configuration/notifications/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/configuration/other` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Bpage.svelte) | — | — |
| `(app)/configuration/other/academic-disciplines` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/academic-disciplines/%2Bpage.svelte) | — | — |
| `(app)/configuration/other/discipline` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/discipline/%2Bpage.svelte) | `configureDisciplinaryAction`, `removeDisciplinaryAction` | — |
| `(app)/configuration/other/grade-scales` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/grade-scales/%2Bpage.ts) | — | — |
| `(app)/configuration/other/placement-statuses` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/placement-statuses/%2Bpage.svelte) | — | — |
| `(app)/configuration/other/staff-roles` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/staff-roles/%2Bpage.svelte) | — | — |
| `(app)/configuration/other/subject-categories` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/subject-categories/%2Bpage.svelte) | `configureSubjectCategory` | — |
| `(app)/configuration/period-grid` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/period-grid/%2Bpage.svelte) | — | — |
| `(app)/configuration/permission-profiles/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/permission-profiles/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/configuration/report-cards/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/report-cards/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/roles/[[role]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/roles/%5B%5Brole%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/school` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/school/%2Bpage.svelte) | `updateSchoolConfiguration` | — |
| `(app)/configuration/staff/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/staff/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/structure` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Bpage.ts) | `configureGradeLevel`, `configureGrading`, `retryGrading` | [GradeLevelFormModal.svelte L182](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/levels/components/GradeLevelFormModal.svelte#L182) |
| `(app)/configuration/structure/classes` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Bpage.svelte) | `assignStaff`, `assignTeacher`, `createClassGroup`, `removeStaffAssignment`, `removeTeacherAssignment`, `updateClassGroupConfiguration` | — |
| `(app)/configuration/structure/classes/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/structure/classes/[[id]]/(tabs)/assignments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.svelte) | — | — |
| `(app)/configuration/structure/classes/[[id]]/(tabs)/profile` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte) | — | — |
| `(app)/configuration/structure/details` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/%2Bpage.svelte) | — | — |
| `(app)/configuration/structure/details/report-cards/[...rest]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/report-cards/%5B...rest%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/structure/subjects` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Bpage.svelte) | `configureReportModules`, `configureReportSettings`, `getReportConfiguration` | — |
| `(app)/configuration/structure/subjects/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/structure/subjects/[[id]]/(tabs)/logbook` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%28tabs%29/logbook/%2Bpage.svelte) | — | — |
| `(app)/configuration/structure/subjects/[[id]]/(tabs)/progression` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%28tabs%29/progression/%2Bpage.svelte) | — | — |
| `(app)/configuration/structure/subjects/level/[[level]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/level/%5B%5Blevel%5D%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/subjects/[...path]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/subjects/%5B...path%5D/%2Bpage.ts) | — | — |
| `(app)/configuration/tools` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/%2Bpage.svelte) | — | [TimetableSolverOptionsPanel.svelte L137](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/components/TimetableSolverOptionsPanel.svelte#L137), [TimetableSolverOptionsPanel.svelte L146](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/components/TimetableSolverOptionsPanel.svelte#L146) |
| `(app)/configuration/tools/finance-checks` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/finance-checks/%2Bpage.svelte) | — | — |
| `(app)/configuration/tools/teacher-assignments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/teacher-assignments/%2Bpage.svelte) | `assignTeacher`, `removeTeacherAssignment` | — |
| `(app)/dashboard` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/dashboard/%2Bpage.svelte) | `getSchoolOverview` | — |
| `(app)/finance` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Bpage.ts) | — | — |
| `(app)/finance/billing` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Bpage.svelte) | — | — |
| `(app)/finance/billing/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/finance/billing/[[id]]/history` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/history/%2Bpage.svelte) | — | — |
| `(app)/finance/billing/[[id]]/payments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/payments/%2Bpage.svelte) | — | — |
| `(app)/finance/fees` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%2Bpage.svelte) | — | — |
| `(app)/finance/fees/[feeId]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%5BfeeId%5D/%2Bpage.svelte) | — | — |
| `(app)/finance/payment` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/payment/%2Bpage.svelte) | — | — |
| `(app)/finance/reconciliation` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/reconciliation/%2Bpage.ts) | — | — |
| `(app)/school/administration` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/administration/%2Bpage.svelte) | — | — |
| `(app)/school/announcements/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/school/calendar` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/calendar/%2Bpage.svelte) | `createCalendarEvent` | — |
| `(app)/school/corrections` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/corrections/%2Bpage.svelte) | `getTeacherCorrection`, `listTeacherCorrections` | — |
| `(app)/school/events/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | [IncidentResolveModal.svelte L197](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/components/IncidentResolveModal.svelte#L197) |
| `(app)/school/family-feedback` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Bpage.svelte) | `getStaffFeedbackHistory`, `getStaffFeedbackHistoryExport` | — |
| `(app)/school/family-feedback/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/school/family-feedback/[[id]]/(tabs)/audience` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/audience/%2Bpage.svelte) | — | — |
| `(app)/school/family-feedback/[[id]]/(tabs)/moderation` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/moderation/%2Bpage.svelte) | — | — |
| `(app)/school/family-feedback/[[id]]/(tabs)/results` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/results/%2Bpage.svelte) | — | — |
| `(app)/school/family-feedback/[[id]]/(tabs)/setup` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/setup/%2Bpage.svelte) | — | — |
| `(app)/school/guardians` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%2Bpage.svelte) | `getGuardianDirectory`, `registerGuardian`, `removeGuardian`, `updateGuardianProfile` | — |
| `(app)/school/guardians/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/school/marks-review` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/marks-review/%2Bpage.svelte) · [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/marks-review/%2Bpage.ts) | — | — |
| `(app)/school/messages/[[id]]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/messages/%5B%5Bid%5D%5D/%2Bpage.svelte) | — | — |
| `(app)/school/staff` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Bpage.svelte) | `applyStaffPermissionProfile`, `assignStaffPermission`, `configureStaffPermissionScopeDefaults`, `getStaffDirectory`, `registerStaffMember`, `removeStaffMember`, `removeStaffPermission`, `removeStaffPermissionProfile`, `reorderStaffPermissionProfiles`, `updateStaffMemberProfile`, `updateStaffMemberStatus` | — |
| `(app)/school/staff/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/school/staff/[[id]]/(tabs)/assignments` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.ts) | — | — |
| `(app)/school/staff/[[id]]/(tabs)/permissions` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/permissions/%2Bpage.svelte) | — | — |
| `(app)/school/staff/[[id]]/(tabs)/profile` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte) | — | — |
| `(app)/school/students` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Bpage.svelte) | `addStudentInvolvement`, `createStudentNote`, `enrollStudent`, `getClassRosterMemberIds`, `getStudentContacts`, `getStudentDirectory`, `getStudentGradeHistory`, `getStudentNotesWithAuthors`, `getStudentSubjectEnrollments`, `linkGuardianToStudent`, `publishStudentPhoto`, `recordIncident`, `registerStudent`, `reviewStudentPhoto`, `transferStudent`, `updateStudentNote`, `updateStudentProfile` | — |
| `(app)/school/students/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Bpage.ts) | — | [StudentDetailHeader.svelte L60](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/components/StudentDetailHeader.svelte#L60) |
| `(app)/school/students/[[id]]/(tabs)/attendance` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/attendance/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/documents` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/enrollments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/enrollments/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/finances` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/finances/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/grades` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/grades/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/incidents` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/incidents/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/profile` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte) | — | — |
| `(app)/school/students/[[id]]/(tabs)/report-card` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/report-card/%2Bpage.svelte) | — | [StudentReportCardPanel.svelte L220](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/report-card/StudentReportCardPanel.svelte#L220) |
| `(app)/school/teacher-assignments` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teacher-assignments/%2Bpage.ts) | — | — |
| `(app)/school/teachers` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Bpage.svelte) | `assignTeacher`, `getTeacherDirectory`, `getTeacherTimetable`, `registerTeacher`, `removeTeacher`, `removeTeacherAssignment`, `updateTeacherProfile`, `updateTeacherStatus` | — |
| `(app)/school/teachers/[[id]]` | [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Bpage.ts) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/assignments` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/availability` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/availability/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/documents` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/evaluations` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/evaluations/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/family-feedback` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/family-feedback/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/profile` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte) | — | — |
| `(app)/school/teachers/[[id]]/(tabs)/timetable` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/timetable/%2Bpage.svelte) | — | — |
| `.` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/%2Bpage.svelte) | — | — |
| `__design` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/__design/%2Bpage.svelte) · [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/__design/%2Bpage.ts) | — | [ReferenceGrading.svelte L36](../../../edaya_frontend/apps/webapp/src/routes/__design/components/ReferenceGrading.svelte#L36), [ReferenceTasks.svelte L78](../../../edaya_frontend/apps/webapp/src/routes/__design/components/ReferenceTasks.svelte#L78), [ReferenceTasks.svelte L95](../../../edaya_frontend/apps/webapp/src/routes/__design/components/ReferenceTasks.svelte#L95) |
| `account/security` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/account/security/%2Bpage.svelte) | — | — |
| `account_linking/[role]/[token]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/account_linking/%5Brole%5D/%5Btoken%5D/%2Bpage.svelte) · [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/account_linking/%5Brole%5D/%5Btoken%5D/%2Bpage.ts) | — | — |
| `invite` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/invite/%2Bpage.svelte) | — | — |
| `invite/[role]/[token]` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/invite/%5Brole%5D/%5Btoken%5D/%2Bpage.svelte) · [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/invite/%5Brole%5D/%5Btoken%5D/%2Bpage.ts) | — | — |
| `login` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/login/%2Bpage.svelte) | — | — |
| `login/demo` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/login/demo/%2Bpage.svelte) · [+page.ts](../../../edaya_frontend/apps/webapp/src/routes/login/demo/%2Bpage.ts) | — | — |
| `onboarding` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/onboarding/%2Bpage.svelte) | — | — |
| `support` | [+page.svelte](../../../edaya_frontend/apps/webapp/src/routes/support/%2Bpage.svelte) | — | — |

## Shared candidates

- [WeeklyPeriodCalendar.svelte L145](../../../edaya_frontend/apps/webapp/src/lib/components/calendar/WeeklyPeriodCalendar.svelte#L145)
- [AcademicYearSelector.svelte L200](../../../edaya_frontend/apps/webapp/src/lib/components/layout/AcademicYearSelector.svelte#L200)
- [PersonProfileFields.svelte L47](../../../edaya_frontend/apps/webapp/src/lib/components/school/shared/PersonProfileFields.svelte#L47)
- [FormModal.svelte L186](../../../edaya_frontend/apps/webapp/src/lib/components/ui/FormModal.svelte#L186)
- [AttendanceReview.svelte L57](../../../edaya_frontend/apps/webapp/src/lib/smart-components/attendance-review/AttendanceReview.svelte#L57)
- [AttendanceReview.svelte L58](../../../edaya_frontend/apps/webapp/src/lib/smart-components/attendance-review/AttendanceReview.svelte#L58)
- [AttendanceReview.svelte L59](../../../edaya_frontend/apps/webapp/src/lib/smart-components/attendance-review/AttendanceReview.svelte#L59)
- [AccountProfileModal.svelte L83](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/components/AccountProfileModal.svelte#L83)

## Other call names

These methods match the call syntax but have no direct OpenAPI operation of the same name. Trace the feature adapters before inferring backend gaps.

- `commands.applyStaffPermissionProfileOnPage`
- `commands.create`
- `commands.createStaffOnPage`
- `commands.createTeacherOnPage`
- `commands.deleteStaffOnPage`
- `commands.deleteStaffPermissionOnPage`
- `commands.deleteTeacherAssignmentOnPage`
- `commands.deleteTeacherOnPage`
- `commands.deleteTeacherUnavailabilityOnPage`
- `commands.generate`
- `commands.photo`
- `commands.previewDefaultScopes`
- `commands.previewProfileAssignment`
- `commands.publish`
- `commands.remove`
- `commands.removeStaffPermissionProfileOnPage`
- `commands.reorderStaffPermissionProfilesOnPage`
- `commands.saveDefaultScopes`
- `commands.saveStaffPermissionOnPage`
- `commands.saveTeacherAssignmentOnPage`
- `commands.saveTeacherUnavailabilityOnPage`
- `commands.update`
- `commands.updateStaffProfileOnPage`
- `commands.updateStaffProfilePhotoOnPage`
- `commands.updateStaffStatusOnPage`
- `commands.updateTeacherProfileOnPage`
- `commands.updateTeacherProfilePhotoOnPage`
- `commands.updateTeacherStatusOnPage`
