# Staff collection coverage by route

Source audit of the [143 route milestones](tracker/plan.txt) and [toolbar inventory](collection-headers.md). The [shell](lib/app_shell/app_shell_page.dart) dispatches features. Tabs, query parameters and grants determine which child widgets render. A toolbar behind an open profile does not count for that profile. Redirects are listed once and inherit the destination’s behavior. This audit leaves the tracker’s workflow evidence unchanged.

The inventory contains 92 production calls to `DeskCollectionToolbar` in 70 files. The design specimen is excluded. Shared directories and catalogs serve multiple routes.

| Route classification | Count |
| --- | ---: |
| Migrated | 36 |
| Retained | 1 |
| Shared | 51 |
| Redirect | 37 |
| Other | 18 |
| Total | 143 |

## Focused checks

- Matched all 143 IDs and paths to the route plan and checked the linked toolbar sources against the production inventory.
- Static analysis and focused Staff and shared design widget tests passed. These include expanding histories, opening secondary actions, and laying out the toolbar at 320 px with 200% text.
- Ran the [browser route checks](tool/live/README.md) against seeded Rust data and inspected the rendered pages for notification delivery (R040D), billing history (R076), campaign audience (R089), guardian profile (R094) and teacher availability (R116). Rechecked the first three after correcting the shell title for detail pages.
- Full workflow verification remains deferred. The classifications below describe source coverage.

## Migrated (36)

All 20 gaps and 6 partial routes now use the shared toolbar, along with 10 of the 11 routes flagged for individual review. Unsupported controls stay hidden and commands remain scoped to the collection or record.

| Milestone | Route | Previous | Surface | Source |
| --- | --- | --- | --- | --- |
| R005 | `/classes/[classId]/attendance/[id]` | Review | Daily register uses progress and a bulk marking action. Save and reset remain part of the attendance form. | [register](lib/features/attendance/register.dart) |
| R009 | `/classes/[classId]/evaluations/[id]/grading` | Gap | Student marks, submission history and corrections share the toolbar pattern. Grade entry stays a form. | [grading_page](lib/features/assessments/grading_page.dart) |
| R012 | `/classes/[classId]/report-cards/[id]` | Review | Class report publication history is a collapsible collection. Marks and comments remain part of the report. | [report_page](lib/features/report_cards/report_page.dart) |
| R016 | `/classes/[classId]/students/[id]/documents` | Partial | Document templates and expandable earlier copies with copy counts. | [student_documents](lib/features/students/documents/student_documents.dart) |
| R017 | `/classes/[classId]/students/[id]/enrollments` | Gap | Optional subjects and placement history use independent headers. | [annual_profile](lib/features/students/profile/annual_profile.dart) · [student_profile_page](lib/features/students/profile/student_profile_page.dart) |
| R018 | `/classes/[classId]/students/[id]/finances` | Partial | Account commands, multiple assigned fees and the account activity list. | [student_finances](lib/features/students/finances/student_finances.dart) |
| R021 | `/classes/[classId]/students/[id]/profile` | Gap | Linked guardians, teaching notes and placement history use related list headers. | [student_profile_page](lib/features/students/profile/student_profile_page.dart) |
| R022 | `/classes/[classId]/students/[id]/report-card` | Review | Class student report uses the shared publication history. Its period selector stays with the report. | [report_page](lib/features/report_cards/report_page.dart) |
| R031 | `/classes/[classId]/timetable/[id]/attendance` | Review | Session roster uses progress and Take attendance. Bulk editing keeps its save and close controls. | [register](lib/features/attendance/register.dart) |
| R040D | `/configuration/notification-log/[id]` | Review | Channel count plus independently expandable delivery attempts. Expired details remain hidden. | [delivery_page](lib/features/notification_log/delivery_page.dart) |
| R041 | `/configuration/notifications` | Partial | Expandable channel availability and template variants, alongside the existing templates toolbar. | [school_notifications_page](lib/features/school_notifications/school_notifications_page.dart) |
| R051D | `/configuration/permission-profiles/[id]` | Review | Read-only permission groups share the count, staff scope, edit action and delete menu. Profile navigation stays above. | [permission_profiles_page](lib/features/permission_profiles/permission_profiles_page.dart) |
| R069 | `/configuration/tools` | Partial | Planner subject rows and generation results join the class selection, import files, preview and history toolbars. | [import_page](lib/features/tools/imports/import_page.dart) · [import_rows](lib/features/tools/imports/import_rows.dart) · [planner_subjects](lib/features/tools/generation/planner_subjects.dart) · [planner_review](lib/features/tools/generation/planner_review.dart) |
| R075 | `/finance/billing/[id]` | Review | Installment count for scheduled charges. A single due date remains a fact. | [charge_page](lib/features/billing/charge_page.dart) |
| R076 | `/finance/billing/[id]/history` | Gap | Charge commands share one menu and the History tab shows the event count. | [charge_page](lib/features/billing/charge_page.dart) · [charge_activity](lib/features/billing/charge_activity.dart) |
| R077 | `/finance/billing/[id]/payments` | Gap | Applied amount or allocation count on the Payments tab. | [charge_activity](lib/features/billing/charge_activity.dart) |
| R079 | `/finance/fees/[feeId]` | Gap | Automatic billing runs with retry kept on the individual run. | [fee_detail](lib/features/fees/fee_detail.dart) |
| R083D | `/school/announcements/[id]` | Gap | Publish is the primary action. The recipient count and announcement menu share the toolbar above the audience. Delivery history expands in place. | [announcement_detail](lib/features/announcements/announcement_detail.dart) |
| R086D | `/school/events/[id]` | Review | Participants and disciplinary measures use separate counts. The incident narrative and dates remain facts. | [incidents_page](lib/features/incidents/incidents_page.dart) |
| R089 | `/school/family-feedback/[id]/audience` | Gap | Assignment snapshot with a campaign action menu and target count. | [campaign_detail](lib/features/family_feedback/campaign_detail.dart) · [campaign_review](lib/features/family_feedback/campaign_review.dart) |
| R090 | `/school/family-feedback/[id]/moderation` | Gap | Separate headers for moderation targets and authorized private comments. | [campaign_review](lib/features/family_feedback/campaign_review.dart) |
| R091 | `/school/family-feedback/[id]/results` | Gap | Target selector with icon reset and the visible result count. | [campaign_review](lib/features/family_feedback/campaign_review.dart) |
| R094 | `/school/guardians/[id]` | Gap | Linked students and invitation history have separate headers. | [guardian_profile_page](lib/features/guardians/guardian_profile_page.dart) · [account_invitations](lib/common/profile/account_invitations.dart) |
| R100 | `/school/staff/[id]/permissions` | Gap | Shared permission actions menu, prioritized profile bindings and expandable individual grants. | [staff_permissions](lib/features/staff/permissions/staff_permissions.dart) |
| R101 | `/school/staff/[id]/profile` | Gap | Expandable invitation history includes account status, delivery action and overflow for revocation. | [account_invitations](lib/common/profile/account_invitations.dart) |
| R105 | `/school/students/[id]/documents` | Partial | Document templates and expandable earlier copies with copy counts. | [student_documents](lib/features/students/documents/student_documents.dart) |
| R106 | `/school/students/[id]/enrollments` | Gap | Optional subjects and placement history use independent headers. | [annual_profile](lib/features/students/profile/annual_profile.dart) · [student_profile_page](lib/features/students/profile/student_profile_page.dart) |
| R107 | `/school/students/[id]/finances` | Partial | Account commands, multiple assigned fees and the account activity list. | [student_finances](lib/features/students/finances/student_finances.dart) |
| R110 | `/school/students/[id]/profile` | Gap | Linked guardians, teaching notes and placement history use related list headers. | [student_profile_page](lib/features/students/profile/student_profile_page.dart) |
| R111 | `/school/students/[id]/report-card` | Review | School student report uses the shared publication history. Its period selector stays with the report. | [report_page](lib/features/report_cards/report_page.dart) |
| R116 | `/school/teachers/[id]/availability` | Gap | Rule count and Add unavailability. Rule edits stay on each row. | [teacher_availability](lib/features/teachers/teacher_availability.dart) |
| R118 | `/school/teachers/[id]/evaluations` | Gap | Period selector and assessment count across subject groups. | [teacher_assessments](lib/features/assessments/teacher_assessments.dart) |
| R119 | `/school/teachers/[id]/family-feedback` | Gap | Count of feedback entries returned for the teacher. | [teacher_feedback](lib/features/family_feedback/teacher_feedback.dart) |
| R120 | `/school/teachers/[id]/profile` | Gap | Expandable invitation history includes account status, delivery action and overflow for revocation. | [account_invitations](lib/common/profile/account_invitations.dart) |
| R121 | `/school/teachers/[id]/timetable` | Gap | Date selector and visible session count. Today and previous teaching day are in the menu. | [teacher_timetable](lib/features/teachers/teacher_timetable.dart) |
| R124 | `/account/security` | Review | Sign-in methods have a count and Add method. Authenticator enrollment and unlink confirmation remain separate tasks. | [account_security_page](lib/features/account_security/account_security_page.dart) |

## Retained (1)

The conversation keeps its existing controls.

| Milestone | Route | Previous | Surface | Source |
| --- | --- | --- | --- | --- |
| R096D | `/school/messages/[id]` | Review | A conversation is a chronological transcript with a composer. Loading earlier messages extends the same thread. The conversation directory on R096 owns search and collection actions. | [conversation_page](lib/features/school_messages/conversation_page.dart) |

## Shared (51)

The named collection already used the toolbar in source.

| Milestone | Route | Surface | Source |
| --- | --- | --- | --- |
| R001 | `/account/inbox` | Inbox list | [personal_inbox_page](lib/features/personal_inbox/personal_inbox_page.dart) |
| R004 | `/classes/[classId]/attendance` | Daily registers | [daily_attendance_page](lib/features/attendance/daily_attendance_page.dart) |
| R006 | `/classes/[classId]/evaluations` | Class assessments | [assessments_page](lib/features/assessments/assessments_page.dart) |
| R011 | `/classes/[classId]/report-cards` | Class report cards | [class_reports_page](lib/features/report_cards/class_reports_page.dart) |
| R013 | `/classes/[classId]/students` | Shared people directory, including the class roster | [directory_toolbar](lib/common/directory/directory_toolbar.dart) |
| R015 | `/classes/[classId]/students/[id]/attendance` | Student attendance | [student_attendance](lib/features/attendance/student_attendance.dart) |
| R019 | `/classes/[classId]/students/[id]/grades` | Grade subjects with expandable marks | [student_grades](lib/features/students/grades/student_grades.dart) |
| R020 | `/classes/[classId]/students/[id]/incidents` | School and student incident lists | [incidents_page](lib/features/incidents/incidents_page.dart) |
| R024 | `/classes/[classId]/teaching` | Class subjects | [class_teaching_page](lib/features/class_teaching/class_teaching_page.dart) |
| R026 | `/classes/[classId]/teaching/[id]/logbook` | Lesson log | [teaching_logbook](lib/features/class_teaching/teaching_logbook.dart) |
| R027 | `/classes/[classId]/teaching/[id]/progression` | Chapter progression | [teaching_progression](lib/features/class_teaching/teaching_progression.dart) |
| R028 | `/classes/[classId]/teaching/[id]/students` | Subject enrollment | [teaching_roster](lib/features/class_teaching/teaching_roster.dart) |
| R029 | `/classes/[classId]/timetable` | Class timetable | [class_timetable_page](lib/features/class_timetable/class_timetable_page.dart) |
| R035 | `/configuration/academic` | Academic years and terms | [academic_calendar_page](lib/features/academic_calendar/academic_calendar_page.dart) |
| R037 | `/configuration/family-feedback-templates` | Feedback templates | [feedback_templates_page](lib/features/feedback_templates/feedback_templates_page.dart) |
| R039 | `/configuration/grade-scales` | Grading scales | [grade_scales_page](lib/features/grade_scales/grade_scales_page.dart) |
| R040 | `/configuration/notification-log` | Notification deliveries | [notification_log_page](lib/features/notification_log/notification_log_page.dart) |
| R044 | `/configuration/other/academic-disciplines` | Reference list | [reference_catalog_page](lib/features/reference_catalog/reference_catalog_page.dart) |
| R045 | `/configuration/other/discipline` | Sanctions and rewards | [discipline_catalog_page](lib/features/discipline_catalog/discipline_catalog_page.dart) |
| R047 | `/configuration/other/placement-statuses` | Reference list | [reference_catalog_page](lib/features/reference_catalog/reference_catalog_page.dart) |
| R048 | `/configuration/other/staff-roles` | Reference list | [reference_catalog_page](lib/features/reference_catalog/reference_catalog_page.dart) |
| R049 | `/configuration/other/subject-categories` | Reference list | [reference_catalog_page](lib/features/reference_catalog/reference_catalog_page.dart) |
| R050 | `/configuration/period-grid` | Period grid | [period_grid_page](lib/features/period_grid/period_grid_page.dart) |
| R051 | `/configuration/permission-profiles` | Permission profiles and editor checklist | [permission_profiles_page](lib/features/permission_profiles/permission_profiles_page.dart) · [permission_profile_editor](lib/features/permission_profiles/permission_profile_editor.dart) |
| R057 | `/configuration/structure/classes` | Class list and grade level navigator | [class_groups_page](lib/features/class_groups/class_groups_page.dart) · [grade_levels_page](lib/features/grade_levels/grade_levels_page.dart) |
| R059 | `/configuration/structure/classes/[id]/assignments` | Class staff assignments | [class_assignments](lib/features/class_groups/class_assignments.dart) |
| R061 | `/configuration/structure/details` | Grade level navigator | [grade_levels_page](lib/features/grade_levels/grade_levels_page.dart) |
| R063 | `/configuration/structure/subjects` | Subjects grouped by module | [subject_catalog_page](lib/features/subject_catalog/subject_catalog_page.dart) |
| R066 | `/configuration/structure/subjects/[id]/progression` | Subject chapters | [subject_progression](lib/features/subject_catalog/subject_progression.dart) |
| R070 | `/configuration/tools/finance-checks` | Financial checks | [finance_checks_page](lib/features/finance_checks/finance_checks_page.dart) |
| R071 | `/configuration/tools/teacher-assignments` | Teaching assignments | [teacher_assignment_hub_page](lib/features/teachers/hub/teacher_assignment_hub_page.dart) |
| R074 | `/finance/billing` | Charges | [billing_page](lib/features/billing/billing_page.dart) |
| R078 | `/finance/fees` | Fee list and eligible student selector | [fees_page](lib/features/fees/fees_page.dart) · [fee_assignment](lib/features/fees/fee_assignment.dart) |
| R080 | `/finance/payment` | Payment ledger and student selector | [ledger_page](lib/features/payment_ledger/ledger_page.dart) · [ledger_forms](lib/features/payment_ledger/ledger_forms.dart) |
| R082 | `/school/administration` | Ownership transfers and school support cases | [school_administration_page](lib/features/school_administration/school_administration_page.dart) · [support_page](lib/features/support/support_page.dart) |
| R083 | `/school/announcements` | Announcements | [announcements_page](lib/features/announcements/announcements_page.dart) |
| R084 | `/school/calendar` | School events | [school_calendar_page](lib/features/school_calendar/school_calendar_page.dart) |
| R085 | `/school/corrections` | Corrections | [corrections_page](lib/features/corrections/corrections_page.dart) |
| R086 | `/school/events` | School and student incident lists | [incidents_page](lib/features/incidents/incidents_page.dart) |
| R087 | `/school/family-feedback` | Family feedback campaigns | [campaigns_page](lib/features/family_feedback/campaigns_page.dart) |
| R093 | `/school/guardians` | Shared people directory, including the class roster | [directory_toolbar](lib/common/directory/directory_toolbar.dart) |
| R096 | `/school/messages` | Conversations | [school_messages_page](lib/features/school_messages/school_messages_page.dart) |
| R097 | `/school/staff` | Shared people directory, including the class roster | [directory_toolbar](lib/common/directory/directory_toolbar.dart) |
| R102 | `/school/students` | Shared people directory, including the class roster | [directory_toolbar](lib/common/directory/directory_toolbar.dart) |
| R104 | `/school/students/[id]/attendance` | Student attendance | [student_attendance](lib/features/attendance/student_attendance.dart) |
| R108 | `/school/students/[id]/grades` | Grade subjects with expandable marks | [student_grades](lib/features/students/grades/student_grades.dart) |
| R109 | `/school/students/[id]/incidents` | School and student incident lists | [incidents_page](lib/features/incidents/incidents_page.dart) |
| R113 | `/school/teachers` | Shared people directory, including the class roster | [directory_toolbar](lib/common/directory/directory_toolbar.dart) |
| R115 | `/school/teachers/[id]/assignments` | Teacher assignments | [teacher_assignments](lib/features/teachers/teacher_assignments.dart) |
| R117 | `/school/teachers/[id]/documents` | Teacher document history | [teacher_documents](lib/features/teachers/teacher_documents.dart) |
| R131 | `/support` | Standalone support cases | [support_page](lib/features/support/support_page.dart) |

## Redirect (37)

The route resolves to another surface or depends on the path and permissions.

| Milestone | Route | Surface | Source |
| --- | --- | --- | --- |
| R003 | `/classes/[classId]` | R013 | [staff_router](lib/router/staff_router.dart) |
| R007 | `/classes/[classId]/evaluations/[id]` | R008 | [staff_router](lib/router/staff_router.dart) |
| R010 | `/classes/[classId]/homework` | R006 | [staff_router](lib/router/staff_router.dart) |
| R010D | `/classes/[classId]/homework/[id]` | R008 | [staff_router](lib/router/staff_router.dart) |
| R014 | `/classes/[classId]/students/[id]` | R021 | [staff_router](lib/router/staff_router.dart) |
| R023 | `/classes/[classId]/subjects` | R024 | [staff_router](lib/router/staff_router.dart) |
| R023D | `/classes/[classId]/subjects/[id]` | R027 | [staff_router](lib/router/staff_router.dart) |
| R025 | `/classes/[classId]/teaching/[id]` | R027 | [staff_router](lib/router/staff_router.dart) |
| R030 | `/classes/[classId]/timetable/[id]` | R032 | [staff_router](lib/router/staff_router.dart) |
| R034 | `/configuration` | R061 via grade level routing | [staff_router](lib/router/staff_router.dart) · [grade_level_links](lib/features/grade_levels/grade_level_links.dart) |
| R036 | `/configuration/classes/[...path]` | R057 or its descendants according to the remaining path | [staff_router](lib/router/staff_router.dart) |
| R038 | `/configuration/grade-levels/[...path]` | R061 via grade level routing | [staff_router](lib/router/staff_router.dart) · [grade_level_links](lib/features/grade_levels/grade_level_links.dart) |
| R043 | `/configuration/other` | First permitted reference catalog | [workspace_navigation](lib/router/workspace_navigation.dart) |
| R046 | `/configuration/other/grade-scales` | R039 | [staff_router](lib/router/staff_router.dart) |
| R052 | `/configuration/report-cards` | R063 via report subject mapping | [staff_router](lib/router/staff_router.dart) |
| R052D | `/configuration/report-cards/[id]` | R063 via report subject mapping | [staff_router](lib/router/staff_router.dart) |
| R053 | `/configuration/roles` | R097 | [staff_routes](lib/features/staff/staff_routes.dart) |
| R053D | `/configuration/roles/[role]` | R101 for a valid staff identifier | [staff_routes](lib/features/staff/staff_routes.dart) |
| R055 | `/configuration/staff` | R097 | [staff_routes](lib/features/staff/staff_routes.dart) |
| R055D | `/configuration/staff/[id]` | R101 for a valid staff identifier | [staff_routes](lib/features/staff/staff_routes.dart) |
| R056 | `/configuration/structure` | R061 via grade level routing | [staff_router](lib/router/staff_router.dart) · [grade_level_links](lib/features/grade_levels/grade_level_links.dart) |
| R058 | `/configuration/structure/classes/[id]` | R060 | [staff_router](lib/router/staff_router.dart) |
| R062 | `/configuration/structure/details/report-cards/[...rest]` | R063 via report subject mapping | [staff_router](lib/router/staff_router.dart) |
| R064 | `/configuration/structure/subjects/[id]` | R066 | [staff_router](lib/router/staff_router.dart) |
| R065 | `/configuration/structure/subjects/[id]/logbook` | Subject link resolver to progression for supported catalog subjects | [subject_link_controller](lib/features/subject_catalog/subject_link_controller.dart) |
| R067 | `/configuration/structure/subjects/level` | Level resolution to subject catalog | [subject_catalog_page](lib/features/subject_catalog/subject_catalog_page.dart) · [subject_compatibility](lib/features/subject_catalog/subject_compatibility.dart) |
| R067D | `/configuration/structure/subjects/level/[level]` | Level resolution to subject catalog | [subject_catalog_page](lib/features/subject_catalog/subject_catalog_page.dart) · [subject_compatibility](lib/features/subject_catalog/subject_compatibility.dart) |
| R068 | `/configuration/subjects/[...path]` | R063 or its descendants according to the remaining path | [staff_router](lib/router/staff_router.dart) |
| R073 | `/finance` | R078 | [staff_router](lib/router/staff_router.dart) |
| R081 | `/finance/reconciliation` | R070 | [staff_router](lib/router/staff_router.dart) |
| R088 | `/school/family-feedback/[id]` | R092 | [staff_router](lib/router/staff_router.dart) |
| R095 | `/school/marks-review` | R085 with the grades workflow | [staff_router](lib/router/staff_router.dart) |
| R098 | `/school/staff/[id]` | R101 for a valid staff identifier | [staff_routes](lib/features/staff/staff_routes.dart) |
| R099 | `/school/staff/[id]/assignments` | R100 for a valid staff identifier | [staff_routes](lib/features/staff/staff_routes.dart) |
| R103 | `/school/students/[id]` | R110 | [staff_router](lib/router/staff_router.dart) |
| R112 | `/school/teacher-assignments` | Teacher assignment hub | [staff_router](lib/router/staff_router.dart) |
| R114 | `/school/teachers/[id]` | R120 | [staff_router](lib/router/staff_router.dart) |

## Other (18)

No independent production collection identified in this view.

| Milestone | Route | Surface | Source |
| --- | --- | --- | --- |
| R001D | `/account/inbox/[id]` | Single message | [personal_inbox_page](lib/features/personal_inbox/personal_inbox_page.dart) |
| R002 | `/account/notifications` | Personal notification preferences | [account_notifications_page](lib/features/account_profile/account_notifications_page.dart) |
| R008 | `/classes/[classId]/evaluations/[id]/details` | Assessment facts and attachment links | [assessment_detail](lib/features/assessments/assessment_detail.dart) |
| R032 | `/classes/[classId]/timetable/[id]/details` | Session details | [class_timetable_page](lib/features/class_timetable/class_timetable_page.dart) |
| R033 | `/classes/[classId]/timetable/[id]/logbook` | Session log entry | [session_logbook](lib/features/class_timetable/session_logbook.dart) |
| R042 | `/configuration/notifications/[id]` | Individual event configuration and preview | [school_notifications_page](lib/features/school_notifications/school_notifications_page.dart) |
| R054 | `/configuration/school` | School settings and timetable configuration | [school_profile_page](lib/features/school_profile/school_profile_page.dart) |
| R060 | `/configuration/structure/classes/[id]/profile` | Individual class facts and edit actions | [class_groups_page](lib/features/class_groups/class_groups_page.dart) |
| R072 | `/dashboard` | Dashboard summaries and links | [dashboard_page](lib/features/dashboard/dashboard_page.dart) |
| R092 | `/school/family-feedback/[id]/setup` | Campaign setup and question preview | [campaign_detail](lib/features/family_feedback/campaign_detail.dart) |
| R122 | `/` | Session entry | [staff_router](lib/router/staff_router.dart) |
| R123 | `/__design` | Design specimen, excluded from production count | [sample_collection](lib/features/design_specimens/sample_collection.dart) |
| R125 | `/account_linking/[role]/[token]` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
| R126 | `/invite` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
| R127 | `/invite/[role]/[token]` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
| R128 | `/login` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
| R129 | `/login/demo` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
| R130 | `/onboarding` | Account linking, invitation, authentication or onboarding flow | [staff_router](lib/router/staff_router.dart) |
