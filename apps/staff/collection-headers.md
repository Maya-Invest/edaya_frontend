# Staff collection header inventory

The [app shell](lib/app_shell/app_shell_page.dart) supplies the page title. [DeskCollectionToolbar](../../packages/edaya_web_design/lib/collection_toolbar.dart) supplies the layout for the collections below. The [design contract](../admin/design/contracts.md#staff-collection-headers) defines placement, density and interaction.

The links point to the widget that supplies each toolbar. One widget can serve several routes. Selectors that change the school, academic year, day or working context, inline form lookups, row commands and confirmation steps stay with the content they affect.

See the [route audit](collection-route-audit.md) for individual decisions on embedded collections and views that retain a task-specific layout.

## Focused checks

- [Toolbar tests](../../packages/edaya_web_design/test/collection_toolbar_test.dart) exercise desktop, phone and enlarged text layouts, selection and the command menu.
- [Menu journey](tool/live/menu.mjs) checks live search presentation, the pending portraits filter, reset and switching the student directory to list view.
- [List journey](tool/live/lists.mjs) checks the class count column and pagination on fees.
- [Billing](test/billing_test.dart) and [imports](test/imports_test.dart) cover the narrow date panel and import outcome filter.

This inventory describes implementation coverage. The [migration tracker](tracker/README.md) records route validation separately.

## Directories and profiles

- [Invitation history for guardians, teachers and staff](lib/common/profile/account_invitations.dart)
- [Sign-in methods](lib/features/account_security/account_security_page.dart)
- [Linked students](lib/features/guardians/guardian_profile_page.dart)
- [Optional student subjects](lib/features/students/profile/annual_profile.dart)
- [Guardians, teaching notes and placement history](lib/features/students/profile/student_profile_page.dart)
- [Staff access, profile bindings and manual grants](lib/features/staff/permissions/staff_permissions.dart)
- [Teacher availability](lib/features/teachers/teacher_availability.dart)
- [Teacher assessments by period](lib/features/assessments/teacher_assessments.dart)
- [Teacher feedback campaigns](lib/features/family_feedback/teacher_feedback.dart)
- [Teacher agenda](lib/features/teachers/teacher_timetable.dart)
- [Students, class rosters, guardians, staff and teachers](lib/common/directory/directory_toolbar.dart)
- [Student attendance history](lib/features/attendance/student_attendance.dart)
- [Student grades](lib/features/students/grades/student_grades.dart)
- [Student account, PDF requests, fees and movements](lib/features/students/finances/student_finances.dart)
- [Student documents and earlier copies](lib/features/students/documents/student_documents.dart)
- [Teacher assignments on a profile](lib/features/teachers/teacher_assignments.dart)
- [Teacher document history](lib/features/teachers/teacher_documents.dart)

## School and configuration

- [Academic years and terms](lib/features/academic_calendar/academic_calendar_page.dart)
- [School events](lib/features/school_calendar/school_calendar_page.dart)
- [Grade levels](lib/features/grade_levels/grade_levels_page.dart)
- [Classes by grade level](lib/features/class_groups/class_groups_page.dart)
- [Class staff assignments](lib/features/class_groups/class_assignments.dart)
- [Subjects](lib/features/subject_catalog/subject_catalog_page.dart)
- [Chapters](lib/features/subject_catalog/subject_progression.dart)
- [Grade scales](lib/features/grade_scales/grade_scales_page.dart)
- [Period grid](lib/features/period_grid/period_grid_page.dart)
- [Sanctions and rewards](lib/features/discipline_catalog/discipline_catalog_page.dart)
- [Shared reference lists](lib/features/reference_catalog/reference_catalog_page.dart)
- [Permission profiles and grouped permissions](lib/features/permission_profiles/permission_profiles_page.dart)
- [Permission checklist](lib/features/permission_profiles/permission_profile_editor.dart)
- [Ownership transfers](lib/features/school_administration/school_administration_page.dart)
- [Support cases in school administration and standalone support](lib/features/support/support_page.dart)

## Class work

- [Marks, submission history and corrections](lib/features/assessments/grading_page.dart)
- [Daily and session attendance registers](lib/features/attendance/register.dart)
- [Report publication history](lib/features/report_cards/report_page.dart)
- [School teacher assignments](lib/features/teachers/hub/teacher_assignment_hub_page.dart)
- [Subjects taught](lib/features/class_teaching/class_teaching_page.dart)
- [Teaching progression](lib/features/class_teaching/teaching_progression.dart)
- [Lesson logbook](lib/features/class_teaching/teaching_logbook.dart)
- [Participation by date](lib/features/class_teaching/teaching_roster.dart)
- [Class timetable](lib/features/class_timetable/class_timetable_page.dart)
- [Daily attendance](lib/features/attendance/daily_attendance_page.dart)
- [Assessments](lib/features/assessments/assessments_page.dart)
- [Class reports](lib/features/report_cards/class_reports_page.dart)
- [Incidents, participants and disciplinary actions](lib/features/incidents/incidents_page.dart)
- [Corrections](lib/features/corrections/corrections_page.dart)

## Communication

- [Announcement recipients and delivery history](lib/features/announcements/announcement_detail.dart)
- [Delivery channels and attempts](lib/features/notification_log/delivery_page.dart)
- [Campaign actions](lib/features/family_feedback/campaign_detail.dart)
- [Audience snapshot, moderation targets, comments and aggregate results](lib/features/family_feedback/campaign_review.dart)
- [Personal inbox](lib/features/personal_inbox/personal_inbox_page.dart)
- [School messages](lib/features/school_messages/school_messages_page.dart)
- [Announcements](lib/features/announcements/announcements_page.dart)
- [School notifications, channel availability and variants](lib/features/school_notifications/school_notifications_page.dart)
- [Delivery log](lib/features/notification_log/notification_log_page.dart)
- [Feedback templates](lib/features/feedback_templates/feedback_templates_page.dart)
- [Family feedback campaigns](lib/features/family_feedback/campaigns_page.dart)

## Finance

- [Charge history and payment allocations](lib/features/billing/charge_activity.dart)
- [Charge commands and installments](lib/features/billing/charge_page.dart)
- [Automatic billing runs](lib/features/fees/fee_detail.dart)
- [Fees](lib/features/fees/fees_page.dart)
- [Eligible students for fee assignment](lib/features/fees/fee_assignment.dart)
- [Billing](lib/features/billing/billing_page.dart)
- [Payment ledger](lib/features/payment_ledger/ledger_page.dart)
- [Student selection for payments and refunds](lib/features/payment_ledger/ledger_forms.dart)
- [Finance checks](lib/features/finance_checks/finance_checks_page.dart)

## Tools

- [Timetable generation results](lib/features/tools/generation/planner_review.dart)
- [Class and subject selection for timetable generation](lib/features/tools/generation/planner_subjects.dart)
- [Import files and session history](lib/features/tools/imports/import_page.dart)
- [Import preview and execution rows](lib/features/tools/imports/import_rows.dart)

## Design reference

- [Standalone and related list specimens](lib/features/design_specimens/sample_collection.dart)
