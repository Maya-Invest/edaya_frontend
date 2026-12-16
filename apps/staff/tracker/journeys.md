# Cross-route journeys

[Implementation order](README.md) · [Review procedure](guide.md)

These checks cover interactions between completed routes. Each requires all the listed milestones and its own observed result.

## J01

**Admission and recovery** · Verified · [Evidence](evidence/J01.json)

Anonymous and returning accounts, OTP, provisioning, error recovery, expiry and logout. Verify Back never reveals stale data.

[R122](access-and-workspace.md#r122) `/` · [R128](access-and-workspace.md#r128) `/login` · [R124](access-and-workspace.md#r124) `/account/security` · [R130](access-and-workspace.md#r130) `/onboarding` · [S001](access-and-workspace.md#s001) App shell · [R072](operations-and-dashboard.md#r072) `/dashboard`

## J02

**Invitation and linking** · Verified · [Evidence](evidence/J02.json)

Hosted and local URLs, invalid issuer, explicit acceptance, recovery and original workspace without exposing tokens.

**Seeded Rust** [invitation](live.md#invitation)

[R125](access-and-workspace.md#r125) `/account_linking/[role]/[token]` · [R126](access-and-workspace.md#r126) `/invite` · [R127](access-and-workspace.md#r127) `/invite/[role]/[token]` · [R128](access-and-workspace.md#r128) `/login` · [R124](access-and-workspace.md#r124) `/account/security` · [R130](access-and-workspace.md#r130) `/onboarding` · [S001](access-and-workspace.md#s001) App shell

## J03

**Account and school switch** · Verified · [Evidence](evidence/J03.json)

Profile query, notification and security return, dirty work, grant loss, school and year change, support and reload.

**Seeded Rust** [years](live.md#years) · [support](live.md#support)

[S001](access-and-workspace.md#s001) App shell · [R002](notifications-and-communications.md#r002) `/account/notifications` · [R124](access-and-workspace.md#r124) `/account/security` · [R072](operations-and-dashboard.md#r072) `/dashboard` · [R102](guardians-and-students.md#r102) `/school/students` · [R131](access-and-workspace.md#r131) `/support`

## J04

**Staff access** · Verified · [Evidence](evidence/J04.json)

Apply a permission profile, inspect scope, reorder an eligible row, follow the legacy link and verify live access in a new session.

**Seeded Rust** [ownership](live.md#ownership) · [class-access](live.md#class-access)

[R051](staff-and-access.md#r051) `/configuration/permission-profiles` · [R051D](staff-and-access.md#r051d) `/configuration/permission-profiles/[id]` · [R097](staff-and-access.md#r097) `/school/staff` · [R101](staff-and-access.md#r101) `/school/staff/[id]/profile` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R099](staff-and-access.md#r099) `/school/staff/[id]/assignments` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments` · [R082](staff-and-access.md#r082) `/school/administration`

## J05

**Guardian round trip** · Verified · [Evidence](evidence/J05.json)

School and class lists to student to guardian and back. Restore search, sort, selection, scroll and focus with restricted-grant and reload cases.

[R102](guardians-and-students.md#r102) `/school/students` · [R103](guardians-and-students.md#r103) `/school/students/[id]` · [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R093](guardians-and-students.md#r093) `/school/guardians` · [R094](guardians-and-students.md#r094) `/school/guardians/[id]` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R014](guardians-and-students.md#r014) `/classes/[classId]/students/[id]` · [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile`

## J06

**Intake and class move** · Verified · [Evidence](evidence/J06.json)

Enroll, assign subjects, move the pupil, refresh rosters and retain prior-year placements.

**Seeded Rust** [intake](live.md#intake)

[R047](school-and-reference-data.md#r047) `/configuration/other/placement-statuses` · [R057](academic-structure.md#r057) `/configuration/structure/classes` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R102](guardians-and-students.md#r102) `/school/students` · [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R017](guardians-and-students.md#r017) `/classes/[classId]/students/[id]/enrollments` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students`

## J07

**Teacher scheduling** · Verified · [Evidence](evidence/J07.json)

Assign a teacher, check availability and collisions, reschedule, compare the class and teacher calendars.

**Seeded Rust** [scheduling](live.md#scheduling)

[R113](teachers-and-assignments.md#r113) `/school/teachers` · [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R116](teachers-and-assignments.md#r116) `/school/teachers/[id]/availability` · [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable` · [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details` · [R121](teaching-and-timetable.md#r121) `/school/teachers/[id]/timetable`

## J08

**Daily attendance** · Verified · [Evidence](evidence/J08.json)

Save a partial day, retry failed rows, justify, review and check both pupil views.

**Seeded Rust** [daily](live.md#daily)

[R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance` · [R005](attendance-and-incidents.md#r005) `/classes/[classId]/attendance/[id]` · [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance` · [R015](attendance-and-incidents.md#r015) `/classes/[classId]/students/[id]/attendance` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

## J09

**Lesson records** · Verified · [Evidence](evidence/J09.json)

Compare scheduled lesson attendance, logbook and corrections. Verify non-lesson and unavailable states.

**Seeded Rust** [lesson](live.md#lesson)

[R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students` · [R026](teaching-and-timetable.md#r026) `/classes/[classId]/teaching/[id]/logbook` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable` · [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details` · [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance` · [R033](teaching-and-timetable.md#r033) `/classes/[classId]/timetable/[id]/logbook` · [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

## J10

**Grading to report** · Verified · [Evidence](evidence/J10.json)

Submit marks, correct, generate, comment, publish, export and compare snapshots before and after a revision.

**Seeded Rust** [grading](live.md#grading) · [reports](live.md#reports)

[R039](school-and-reference-data.md#r039) `/configuration/grade-scales` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R008](assessments-and-reporting.md#r008) `/classes/[classId]/evaluations/[id]/details` · [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading` · [R085](assessments-and-reporting.md#r085) `/school/corrections` · [R108](assessments-and-reporting.md#r108) `/school/students/[id]/grades` · [R019](assessments-and-reporting.md#r019) `/classes/[classId]/students/[id]/grades` · [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards` · [R012](assessments-and-reporting.md#r012) `/classes/[classId]/report-cards/[id]` · [R111](assessments-and-reporting.md#r111) `/school/students/[id]/report-card` · [R022](assessments-and-reporting.md#r022) `/classes/[classId]/students/[id]/report-card`

## J11

**Billing to ledger** · Verified · [Evidence](evidence/J11.json)

Assign a fee, pay, allocate, reverse or refund and reconcile. Simulate an uncertain response and verify no duplicate write.

**Seeded Rust** [fee-retry](live.md#fee-retry)

[R078](fees-and-payments.md#r078) `/finance/fees` · [R079](fees-and-payments.md#r079) `/finance/fees/[feeId]` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R075](fees-and-payments.md#r075) `/finance/billing/[id]` · [R080](fees-and-payments.md#r080) `/finance/payment` · [R077](fees-and-payments.md#r077) `/finance/billing/[id]/payments` · [R076](fees-and-payments.md#r076) `/finance/billing/[id]/history` · [R107](fees-and-payments.md#r107) `/school/students/[id]/finances` · [R018](fees-and-payments.md#r018) `/classes/[classId]/students/[id]/finances` · [R070](fees-and-payments.md#r070) `/configuration/tools/finance-checks`

## J12

**Incident review** · Verified · [Evidence](evidence/J12.json)

Record involvement, apply measures and resolve with a reason. Compare the restricted pupil histories.

**Seeded Rust** [incident](live.md#incident)

[R045](school-and-reference-data.md#r045) `/configuration/other/discipline` · [R086](attendance-and-incidents.md#r086) `/school/events` · [R086D](attendance-and-incidents.md#r086d) `/school/events/[id]` · [R109](attendance-and-incidents.md#r109) `/school/students/[id]/incidents` · [R020](attendance-and-incidents.md#r020) `/classes/[classId]/students/[id]/incidents` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

## J13

**Messaging boundaries** · Verified · [Evidence](evidence/J13.json)

Compare audience, delivery status, unread state and reply permissions. Inspection must never replay delivery.

[R041](notifications-and-communications.md#r041) `/configuration/notifications` · [R042](notifications-and-communications.md#r042) `/configuration/notifications/[id]` · [R040](notifications-and-communications.md#r040) `/configuration/notification-log` · [R040D](notifications-and-communications.md#r040d) `/configuration/notification-log/[id]` · [R001](notifications-and-communications.md#r001) `/account/inbox` · [R001D](notifications-and-communications.md#r001d) `/account/inbox/[id]` · [R096](notifications-and-communications.md#r096) `/school/messages` · [R096D](notifications-and-communications.md#r096d) `/school/messages/[id]` · [R083](notifications-and-communications.md#r083) `/school/announcements` · [R083D](notifications-and-communications.md#r083d) `/school/announcements/[id]`

## J14

**Feedback publication** · Verified · [Evidence](evidence/J14.json)

Open, close, moderate and publish. Check frozen recipients and suppressed teacher results.

[R037](family-feedback.md#r037) `/configuration/family-feedback-templates` · [R087](family-feedback.md#r087) `/school/family-feedback` · [R092](family-feedback.md#r092) `/school/family-feedback/[id]/setup` · [R089](family-feedback.md#r089) `/school/family-feedback/[id]/audience` · [R090](family-feedback.md#r090) `/school/family-feedback/[id]/moderation` · [R091](family-feedback.md#r091) `/school/family-feedback/[id]/results` · [R119](family-feedback.md#r119) `/school/teachers/[id]/family-feedback`

## J15

**Resumable imports and generation** · Verified · [Evidence](evidence/J15.json)

Reopen interrupted imports, confirm partial outcomes in each destination and regenerate selected timetables without duplicates.

[R069](operations-and-dashboard.md#r069) `/configuration/tools` · [R102](guardians-and-students.md#r102) `/school/students` · [R093](guardians-and-students.md#r093) `/school/guardians` · [R097](staff-and-access.md#r097) `/school/staff` · [R113](teachers-and-assignments.md#r113) `/school/teachers` · [R057](academic-structure.md#r057) `/configuration/structure/classes` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression` · [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R080](fees-and-payments.md#r080) `/finance/payment` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

## J16

**Issued documents** · Verified · [Evidence](evidence/J16.json)

Generate, download and void within the correct school and year. Compare both student contexts and teacher records.

**Seeded Rust** [documents](live.md#documents) · [reports](live.md#reports)

[R054](school-and-reference-data.md#r054) `/configuration/school` · [R105](guardians-and-students.md#r105) `/school/students/[id]/documents` · [R016](guardians-and-students.md#r016) `/classes/[classId]/students/[id]/documents` · [R117](teachers-and-assignments.md#r117) `/school/teachers/[id]/documents`

## J17

**Dashboard destinations** · Verified · [Evidence](evidence/J17.json)

Open each permitted action, class risk and attendance destination with the expected filters. Check denied actions and return.

**Seeded Rust** [dashboard](live.md#dashboard)

[R072](operations-and-dashboard.md#r072) `/dashboard` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R061](academic-structure.md#r061) `/configuration/structure/details` · [R102](guardians-and-students.md#r102) `/school/students` · [R086](attendance-and-incidents.md#r086) `/school/events` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance`
