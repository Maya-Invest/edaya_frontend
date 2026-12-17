# Seeded Rust validation

[Tracker](README.md) · [Review procedure](guide.md)

112 / 112 checks passed. [Replay the browser tests](../tool/live/README.md).

Each check reopens every linked milestone until there is a recorded action and independent result on a disposable Rust worker. A journey also waits for its routes. The prior comparison evidence remains available.

## years

[S001](access-and-workspace.md#s001) · [J03](journeys.md#j03)

Switch years and reload the selected school scope.

**Passed on Rust 14980** · [Test](../tool/live/workspace.mjs)

Selected the archived QA year in Flutter, reloaded, then switched back to the published year and reloaded again.

The live staff supplement returned 200 with the selected academic year header on both switches and both reloads. The picker displayed each matching year.

## invitation

[R127](access-and-workspace.md#r127) · [J02](journeys.md#j02)

Check the terms and factor requirements of a real invitation.

**Passed on Rust 14984** · [Test](../tool/live/invitation.mjs)

Ran the seeded Rust worker with enforced terms and privileged factor enrollment. Local static legal HTML was the input to Rust’s parser. Contact verification alone left submission disabled. Flutter sent the computed terms version with each of two requests.

Rust required enrollment without creating a session. A valid authenticator on the same request ID returned recovery codes and a session with secondFactorAt. The address cleared to /invite and Continue reached /onboarding. No external delivery.

## support

[R131](access-and-workspace.md#r131) · [R082](staff-and-access.md#r082) · [J03](journeys.md#j03)

Approve and revoke a temporary support grant.

**Passed on Rust 14980** · [Test](../tool/live/support.mjs)

An isolated platform operator requested five minutes of school.summary access for a new case. The owner approved in Flutter Support and revoked it from Administration.

Rust returned requested, approved and revoked for the same case and sole action. Reloaded Support displayed Revoked with no approval action.

## ownership

[R082](staff-and-access.md#r082) · [J04](journeys.md#j04)

Create, resend and revoke a synthetic owner invitation.

**Passed on Rust 14980** · [Test](../tool/live/workspace.mjs)

Sent a local invitation for an unused synthetic address, resent it, then revoked it through Flutter. The recipient never accepted ownership.

Independent Rust list queries confirmed the same transfer ID, a changed revision on resend and revoked status. Reload showed Revoked with no Resend action.

## class-access

[R059](staff-and-access.md#r059) · [J04](journeys.md#j04)

Persist selected class permissions and remove the assignment.

**Passed on Rust 14980** · [Test](../tool/live/school.mjs)

Created a new, unlinked staff member and assigned only View class rosters on 6ème 1 through Flutter.

The independent staff assignment list returned exactly CLASS_READ on one row. Removal through Flutter left zero matching assignments.

## calendar

[R084](notifications-and-communications.md#r084)

Create, edit and delete a linked school event and check class copies.

**Passed on Rust 14980** · [Test](../tool/live/school.mjs)

Created one event for both 6ème classes in the Flutter editor, renamed it, and deleted it through the grouped event view.

Rust returned the two selected class IDs, the same two event IDs after edit and no matching events after deletion.

## intake

[R102](guardians-and-students.md#r102) · [R013](guardians-and-students.md#r013) · [R106](guardians-and-students.md#r106) · [R017](guardians-and-students.md#r017) · [R028](teaching-and-timetable.md#r028) · [J06](journeys.md#j06)

Assign optional subjects, move a new pupil and compare rosters and placement history.

**Passed on Rust 14980** · [Test](../tool/live/pupils.mjs)

Registered and enrolled a new synthetic pupil, selected the optional PE offering for the full year in Flutter, then transferred the pupil from ci-6a to ci-6b.

The source placement closed. The destination became active with its own PE offering. Both roster queries agreed, the new enrollment view loaded, and the pupil appeared on the destination teaching roster.

## profile

[R110](guardians-and-students.md#r110) · [R021](guardians-and-students.md#r021) · [R103](guardians-and-students.md#r103) · [R014](guardians-and-students.md#r014)

Save health details, relationship, identity, portrait and status for a disposable pupil.

**Passed on Rust 14980** · [Test](../tool/live/pupils.mjs)

Edited the synthetic pupil’s identifier and health details, linked a guardian, changed pickup permission and set the pupil inactive. Published a synthetic portrait on a second pupil before card issuance.

Independent Rust queries returned the normalized identifier, saved health value, a single changed guardian link, inactive status and the photo attachment. No real pupil was used.

## cards

[R013](guardians-and-students.md#r013)

Issue a class roster and two student cards. Correct a missing portrait and retry only the failed card.

**Passed on Rust 14980** · [Test](../tool/live/pupils.mjs)

Request a roster and two cards with only one portrait approved. Publish the missing portrait through a second session, then retry from the original roster.

The retry sent only the failed pupil ID. Exactly one roster request was sent. Separate Rust document-history reads showed both student-id-card.v1 issuances were ready.

## scheduling

[R029](teaching-and-timetable.md#r029) · [R030](teaching-and-timetable.md#r030) · [R032](teaching-and-timetable.md#r032) · [R121](teaching-and-timetable.md#r121) · [J07](journeys.md#j07)

Schedule and move a lesson, verify teacher and class views, collisions and cancellation.

**Passed on Rust 14984** · [Test](../tool/live/teachers.mjs)

Assigned a new teacher with a weekly availability restriction. Generated seven lessons twice, opened the legacy route and details, then selected a conflicting slot. Flutter identified both class overlap and teacher unavailability.

After moving 09:15–10:00 to 17:00–17:45, fresh Rust class and teacher agendas agreed on ID, class and both timestamps. Confirmed cancellation in Flutter and re-read cancelled status.

## documents

[R016](guardians-and-students.md#r016) · [R105](guardians-and-students.md#r105) · [R117](teachers-and-assignments.md#r117) · [R121](teaching-and-timetable.md#r121) · [R029](teaching-and-timetable.md#r029) · [J16](journeys.md#j16)

Issue, download and void student and teacher documents. Check class and teacher timetable PDFs.

**Passed on Rust 14984** · [Test](../tool/live/teachers.mjs)

Flutter issued the class and teacher timetable, a school certificate and a four-field convocation in a new class with a scheduled teacher and pupil. Authenticated downloads produced complete PDFs.

The teacher history recorded ready status, then the exact void reason and timestamp. Both pupil views agreed on the certificate and convocation IDs and numbers. Voiding from one route persisted in the other.

## teacher-login

[R120](teachers-and-assignments.md#r120)

Check quick access on an isolated synthetic teacher without external delivery.

**Passed on Rust 14984** · [Test](../tool/live/teachers.mjs)

Registered a new QA teacher, accepted a local invitation and used Flutter to create and send a code via the fixture mailbox.

The Rust status query returned active email issuance and Flutter offered renewal. No code was displayed or logged.

## daily

[R004](attendance-and-incidents.md#r004) · [R005](attendance-and-incidents.md#r005) · [R104](attendance-and-incidents.md#r104) · [R015](attendance-and-incidents.md#r015) · [R085](assessments-and-reporting.md#r085) · [J08](journeys.md#j08)

Save daily attendance, justify, correct and review the resulting student history.

**Passed on Rust 14983** · [Test](../tool/live/attendance.mjs)

Saved a draft for one pupil, submitted the three-person day and induced a real concurrent edit. Rust returned 409. Retried against the refreshed version and approved a second actor’s requested change.

The corrected mark persisted without overwriting the other pupils. A blank reason was refused, an excused justification persisted, and both student histories agreed with the official day.

## lesson

[R024](teaching-and-timetable.md#r024) · [R026](teaching-and-timetable.md#r026) · [R031](attendance-and-incidents.md#r031) · [R033](teaching-and-timetable.md#r033) · [R085](assessments-and-reporting.md#r085) · [J09](journeys.md#j09)

Persist session attendance, a lesson record, correction and logbook export.

**Passed on Rust 14983** · [Test](../tool/live/attendance.mjs)

Submit lesson attendance, save a class chapter, validate it, then request and approve a locked lesson revision. Check unavailable links for cancelled and assessment sessions.

Rust returned the revised official notes and both whole-class and period-filtered logbook exports downloaded as valid PDFs.

## incident

[R086](attendance-and-incidents.md#r086) · [R086D](attendance-and-incidents.md#r086d) · [R109](attendance-and-incidents.md#r109) · [R020](attendance-and-incidents.md#r020) · [R085](assessments-and-reporting.md#r085) · [J12](journeys.md#j12)

Record an incident, apply a measure, resolve and compare both histories and review.

**Passed on Rust 14983** · [Test](../tool/live/attendance.mjs)

Created and linked an incident to a QA pupil, applied a dated disciplinary action and resolved it with a reason. Approved the teacher’s correction in the review queue.

The Rust sanctions query matched pupil, action and notes. A new read showed the correction. Both student histories showed Resolved without private notes, and an unrelated pupil had an empty history.

## grading

[R006](assessments-and-reporting.md#r006) · [R007](assessments-and-reporting.md#r007) · [R008](assessments-and-reporting.md#r008) · [R009](assessments-and-reporting.md#r009) · [R010](assessments-and-reporting.md#r010) · [R010D](assessments-and-reporting.md#r010d) · [R118](assessments-and-reporting.md#r118) · [R019](assessments-and-reporting.md#r019) · [R108](assessments-and-reporting.md#r108) · [R085](assessments-and-reporting.md#r085) · [R095](assessments-and-reporting.md#r095) · [J10](journeys.md#j10)

Save assessments, submit and correct marks and compare the persisted histories.

**Passed on Rust 14982** · [Test](../tool/live/grading.mjs)

Create, edit and delete homework with an attachment. Submit marks, request a teacher correction and approve it through the staff inbox. Exercise absent, exempt, withdrawn and rejected changes.

The real review queue contained the grade request. Both student histories showed 13 after approval from 9. Withdrawal and rejection preserved the other results.

## reports

[R011](assessments-and-reporting.md#r011) · [R012](assessments-and-reporting.md#r012) · [R111](assessments-and-reporting.md#r111) · [R022](assessments-and-reporting.md#r022) · [R105](guardians-and-students.md#r105) · [R016](guardians-and-students.md#r016) · [J10](journeys.md#j10) · [J16](journeys.md#j16)

Generate, revise, publish and download term and annual reports. Verify the published revision.

**Passed on Rust 14982** · [Test](../tool/live/grading.mjs)

Generate one pupil’s report and the remaining class reports. Save section and homeroom comments, publish and export. Publish a second period, combine the two with weights 1 and 3, then revise the first period after a new mark.

The term and annual PDF downloads matched their issuance IDs. Rust calculated 16 for the annual report. During revision the original 13, comments, sections, source marks and publication version were unchanged. Approval published the revised average of 14.

## dashboard

[R072](operations-and-dashboard.md#r072) · [J17](journeys.md#j17)

Follow the seeded dashboard tasks, calendar, class risks and attendance and check destinations.

**Passed on Rust 14980** · [Test](../tool/live/workspace.mjs)

Clicked all three action items returned by the seed, a class risk, daily attendance, the school calendar, open incidents and the student count.

Eight expected routes opened. The class risk and attendance actions used ci-6b and the grading action used ci-6a. Browser Back returned to the live overview every time.

## fee-retry

[R079](fees-and-payments.md#r079) · [J11](journeys.md#j11)

Retry a failed automatic billing run and check the saved counts and duplicate prevention.

**Passed on Rust 14980** · [Test](../tool/live/recovery.mjs)

Retry a failed automatic fee run through Flutter, then replay the same request against Rust.

The original run completed with 12 charges created and 19 skipped. The replay returned the same run ID and left one record with the same created count.

## portrait-review

[R110](guardians-and-students.md#r110) · [R021](guardians-and-students.md#r021)

Review a guardian-submitted portrait, persist a reasoned rejection and verify the guardian outcome.

**Passed on Rust 14980** · [Test](../tool/live/recovery.mjs)

Upload and submit a demo portrait as a guardian. Open the pending submission in Staff and reject it with a reason.

The independent guardian photo query returned the exact rejection reason and the staff pending list was empty.

## audit-r001

[R001](notifications-and-communications.md#r001)

Personal inbox

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/account/inbox` in Flutter.

The first page ended at message 25 and offered Load more. The original 54-message pagination and literal-search checks used the same Rust fixture.

## audit-r001d

[R001D](notifications-and-communications.md#r001d)

Inbox item

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/account/inbox/notice%3Astaff%253A0` in Flutter.

The encoded ID selected Réunion pédagogique 01 with the right body, sender and read action. The prior Rust read receipt and unread count check remains applicable.

## audit-r002

[R002](notifications-and-communications.md#r002)

Personal notifications

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/account/notifications` in Flutter.

Personal preferences rendered the language and school alert controls. Previous saves, reloads, contact reset and signed photo upload ran on Rust.

## audit-r003

[R003](guardians-and-students.md#r003)

Class entry

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/classes/ci-6a?probe=discard` in Flutter. The final address was `/classes/ci-6a/students`.

The class link dropped the obsolete query and showed six pupils on the class roster.

## audit-r018

[R018](fees-and-payments.md#r018)

Class student finances

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/classes/ci-6a/students/ci-s1/finances` in Flutter.

Rust returned the scoped account statement. The 20,000 refund left 60,000, consistent with the prior ledger and invoice workflow.

## audit-r023

[R023](teaching-and-timetable.md#r023)

Former subject list

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/classes/ci-6a/subjects?tag=a&tag=b` in Flutter. The final address was `/classes/ci-6a/teaching?tag=a&tag=b`.

The teaching list retained both tag values. Class offerings and progress loaded.

## audit-r023d

[R023D](teaching-and-timetable.md#r023d)

Former subject record

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/classes/ci-6a/subjects/ci-cs-6a-fr?tag=a&tag=b` in Flutter. The final address was `/classes/ci-6a/teaching/ci-cs-6a-fr/progression?tag=a&tag=b`.

Both tag values reached the selected French progression. Class and chapter data matched the requested offering.

## audit-r025

[R025](teaching-and-timetable.md#r025)

Teaching default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/classes/ci-6a/teaching/ci-cs-6a-fr?tag=a&tag=b` in Flutter. The final address was `/classes/ci-6a/teaching/ci-cs-6a-fr/progression?tag=a&tag=b`.

The default teaching tab retained both tags and opened the French progression for 6ème 1.

## audit-r027

[R027](teaching-and-timetable.md#r027)

Verify grade-wide chapter actions from class progression.

**Passed on Rust 14980** · [Test](../tool/live/changes.mjs)

Created a chapter from French class progression, reopened it from the catalog menu, edited it and confirmed removal.

The new subject-matter record belonged to French. The edit preserved its ID. Rust returned no matching row after deletion and the class list no longer displayed the chapter.

## audit-r034

[R034](academic-structure.md#r034)

Configuration entry

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration?levelQ=ignored` in Flutter. The final address was `/configuration/structure/details?gradeLevel=ci-gl-6`.

The entry discarded the ignored level search and selected ci-gl-6. The live grade could be edited but deletion was blocked by its classes.

## audit-r035

[R035](school-and-reference-data.md#r035)

Academic calendar

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/academic` in Flutter. The final address was `/configuration/academic?year=2025-ci`.

The current year and third term loaded. The existing Rust evidence covers creation, overlap validation, publish, archive, deletion and CSV.

## audit-r036

[R036](staff-and-access.md#r036)

Old class paths

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/classes/ci-6a/assignments?q=6` in Flutter. The final address was `/configuration/structure/classes/ci-6a/assignments?q=6&gradeLevel=ci-gl-6`.

The nested alias selected the assignments tab for ci-6a, retained q=6 and resolved ci-gl-6.

## audit-r037

[R037](family-feedback.md#r037)

Feedback templates

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/family-feedback-templates` in Flutter.

The default template had three questions and comments off. Existing Rust evidence covers create, update, archive and reload.

## audit-r038

[R038](academic-structure.md#r038)

Old grade levels

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/grade-levels/ci-gl-6/extra?modal=grading` in Flutter. The final address was `/configuration/structure/details?modal=edit-level&gradeLevel=ci-gl-6`.

The nested alias opened the edit-level form for ci-gl-6. No grade was saved on entry.

## audit-r039

[R039](school-and-reference-data.md#r039)

Grading scales

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/grade-scales` in Flutter.

The default grading scale loaded four intervals and a score tester. Prior Rust CRUD and reload evidence covers scale and interval changes.

## audit-r040

[R040](notifications-and-communications.md#r040)

Notification log

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/notification-log` in Flutter.

Seeded delivery records and Load more rendered. The separate receipt and conversation exclusions match the previous history checks.

## audit-r040d

[R040D](notifications-and-communications.md#r040d)

Delivery details

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/notification-log/notice%3Astaff%253A0` in Flutter.

The encoded receipt resolved to the first staff delivery and offered technical details. The earlier Rust trail check verified provider status without resending.

## audit-r041

[R041](notifications-and-communications.md#r041)

School notifications

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/notifications` in Flutter.

Event groups with channel controls loaded. The original Rust run exercised version conflict recovery, settings saves and CSV.

## audit-r042

[R042](notifications-and-communications.md#r042)

Notification template

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/notifications/announcement.published` in Flutter.

The announcement event opened a localized Rust preview with five variables. Previous saved channel changes and invitation restrictions were exercised on Rust.

## audit-r043

[R043](school-and-reference-data.md#r043)

Other settings landing

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other?keep=a&keep=b` in Flutter. The final address was `/configuration/other/academic-disciplines?keep=a&keep=b`.

The owner landed on Academic disciplines with both keep parameters and the seeded empty state.

## audit-r044

[R044](school-and-reference-data.md#r044)

Academic disciplines

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/academic-disciplines` in Flutter.

The live list returned empty. The recorded owner CRUD check created, renamed, deactivated and deleted a discipline with Rust readbacks.

## audit-r045

[R045](school-and-reference-data.md#r045)

Disciplinary catalog

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/discipline` in Flutter.

The seeded school returned an empty action directory with CSV export. Prior Rust creation, update and deletion are documented with a final empty reload.

## audit-r046

[R046](school-and-reference-data.md#r046)

Old grading scales

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/grade-scales?tag=a&tag=b` in Flutter. The final address was `/configuration/grade-scales?tag=a&tag=b`.

The alias preserved both tags and selected the canonical grading scale and score tester.

## audit-r047

[R047](school-and-reference-data.md#r047)

Placement statuses

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/placement-statuses` in Flutter.

The empty placement status list loaded. The first review confirmed creation, rename, deactivation and removal in Rust.

## audit-r048

[R048](school-and-reference-data.md#r048)

Staff roles

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/staff-roles` in Flutter.

The role list loaded with no custom roles. The recorded CRUD check used an independent Rust read after each change.

## audit-r049

[R049](school-and-reference-data.md#r049)

Subject categories

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/other/subject-categories` in Flutter.

The catalog returned the empty state after loading. The earlier live language category creation, rename and deletion checks cover the editor.

## audit-r050

[R050](school-and-reference-data.md#r050)

Weekly grid

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/period-grid` in Flutter. The final address was `/configuration/period-grid?year=2025-ci`.

The published year’s grid loaded afternoon slots. Prior Rust evidence covers the second-year wizard and drawing, moving, resizing and deleting periods.

## audit-r051

[R051](staff-and-access.md#r051)

Permission profile catalog

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/permission-profiles` in Flutter.

The owner catalog and permission definitions loaded. The creation, preview and delete evidence is complemented by the new bound-profile check on R051D.

## audit-r051d

[R051D](staff-and-access.md#r051d)

Verify impact for a profile attached to real fixture staff.

**Passed on Rust 14980** · [Test](../tool/live/changes.mjs)

Assigned a new class reader profile to one disposable staff member. In Flutter added pupil read access and previewed the effects before saving.

Rust reported exactly the intended staff member and class. A fresh profile read was unchanged before Save. After Save the new permission was persisted and the expanded staff binding showed the class scope.

## audit-r052

[R052](academic-structure.md#r052)

Old report models

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/report-cards?gradeLevel=ci-gl-5&drop=1` in Flutter. The final address was `/configuration/structure/subjects?gradeLevel=ci-gl-5`.

The obsolete list opened Subjects for ci-gl-5 and discarded the unrelated flag.

## audit-r052d

[R052D](academic-structure.md#r052d)

Old report model record

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/report-cards/old?gradeLevel=ci-gl-5&drop=1` in Flutter. The final address was `/configuration/structure/subjects?gradeLevel=ci-gl-5`.

A model ID did not open an editor. The catalog respected ci-gl-5 and discarded the other flag.

## audit-r053

[R053](staff-and-access.md#r053)

Legacy roles list

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/roles?drop=1` in Flutter. The final address was `/school/staff`.

The retired role matrix resolved to the staff directory with the stale query removed.

## audit-r053d

[R053D](staff-and-access.md#r053d)

Legacy role link

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/roles/ci-st5?drop=1` in Flutter. The final address was `/school/staff/ci-st5/profile`.

The former role value selected the matching staff profile and cleared the stale query.

## audit-r054

[R054](school-and-reference-data.md#r054)

School profile

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/school` in Flutter.

Rust returned the branding slots, including the empty stamp. Prior live checks cover identity, asset upload, issuer details and timetable defaults.

## audit-r055

[R055](staff-and-access.md#r055)

Legacy staff list

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/staff?tag=a&tag=b` in Flutter. The final address was `/school/staff?tag=a&tag=b`.

The legacy staff list retained both tag values and rendered the directory.

## audit-r055d

[R055D](staff-and-access.md#r055d)

Legacy staff record

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/staff/ci-st5?tag=a&tag=b` in Flutter. The final address was `/school/staff/ci-st5/profile?tag=a&tag=b`.

The matching staff profile and its invitation history loaded with both tags intact.

## audit-r056

[R056](academic-structure.md#r056)

Structure entry

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure?gradeLevel=ci-gl-6&levelQ=Six` in Flutter. The final address was `/configuration/structure/details?gradeLevel=ci-gl-6&levelQ=Six`.

The details redirect retained the specified grade and level search and rendered its two classes.

## audit-r057

[R057](academic-structure.md#r057)

Class directory

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/classes` in Flutter. The final address was `/configuration/structure/classes?gradeLevel=ci-gl-6`.

The grade-specific class list and Add class control loaded. Previous Rust creation verified daily attendance, suggested name and capacity.

## audit-r058

[R058](academic-structure.md#r058)

Class default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/classes/ci-6a?tag=a&tag=b` in Flutter. The final address was `/configuration/structure/classes/ci-6a/profile?tag=a&tag=b&gradeLevel=ci-gl-6`.

The alias preserved both tags and resolved the existing 6ème 1 profile and grade.

## audit-r060

[R060](academic-structure.md#r060)

Class profile

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/classes/ci-6a/profile` in Flutter. The final address was `/configuration/structure/classes/ci-6a/profile?gradeLevel=ci-gl-6`.

The selected class showed six pupils, capacity 35 and session attendance. The prior synthetic class update and fresh attendance-mode read ran on Rust.

## audit-r061

[R061](academic-structure.md#r061)

Grade levels

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/details` in Flutter. The final address was `/configuration/structure/details?gradeLevel=ci-gl-6`.

The default grade displayed a two-class deletion lock and grading settings. Existing Rust records also demonstrate unused-grade creation, update and removal.

## audit-r062

[R062](academic-structure.md#r062)

Structure model links

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/details/report-cards/old/more?gradeLevel=ci-gl-5&drop=1` in Flutter. The final address was `/configuration/structure/subjects?gradeLevel=ci-gl-5`.

The nested report model redirect kept ci-gl-5, removed the unrelated field and displayed that grade’s subject catalog.

## audit-r063

[R063](academic-structure.md#r063)

Subject catalog and report modules

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/subjects` in Flutter. The final address was `/configuration/structure/subjects?gradeLevel=ci-gl-6`.

The default catalog loaded modules and ungrouped subjects. The previous Rust write checks include category, module order, report threshold and removal.

## audit-r064

[R064](academic-structure.md#r064)

Subject default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/subjects/ci-subj-fr?tag=a&tag=b` in Flutter. The final address was `/configuration/structure/subjects/ci-subj-fr/progression?tag=a&tag=b&gradeLevel=ci-gl-6`.

The French subject opened its chapter list with both tags and the resolved grade.

## audit-r065

[R065](academic-structure.md#r065)

Subject logbook

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/subjects/ci-subj-fr/logbook?q=Fran&tab=logbook&task=a` in Flutter. The final address was `/configuration/structure/subjects/ci-subj-fr/progression?q=Fran&gradeLevel=ci-gl-6`.

The subject-level logbook redirected to French progression with q=Fran. The obsolete tab and task were removed.

## audit-r066

[R066](academic-structure.md#r066)

Persist grade catalog chapter changes across class and grade views.

**Passed on Rust 14980** · [Test](../tool/live/changes.mjs)

Followed the class action into the grade subject editor. Created, revised and deleted a temporary chapter through Flutter.

The Rust subject-matter list returned the new chapter ID, the same ID with revised name and finally no such chapter. The prior subject edits, grade links and conflicts remain documented.

## audit-r067

[R067](academic-structure.md#r067)

Legacy level selection

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/subjects/level?q=%20Math%20&drop=1` in Flutter. The final address was `/configuration/structure/subjects?q=Math&gradeLevel=ci-gl-6`.

The default grade catalog trimmed q to Math, dropped the unrelated field and showed Mathematics.

## audit-r067d

[R067D](academic-structure.md#r067d)

Legacy named level

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/structure/subjects/level/Cinqui%C3%A8me?q=%20Math%20&drop=1` in Flutter. The final address was `/configuration/structure/subjects?q=Math&gradeLevel=ci-gl-5`.

The encoded Cinquième name selected ci-gl-5 with trimmed search and no unrelated field.

## audit-r068

[R068](academic-structure.md#r068)

Old subject paths

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/subjects/ci-subj-fr/logbook?q=Fran` in Flutter. The final address was `/configuration/structure/subjects/ci-subj-fr/progression?q=Fran&gradeLevel=ci-gl-6`.

The old nested logbook path reached the canonical French chapter list with the original search.

## audit-r069

[R069](operations-and-dashboard.md#r069)

Tools and imports

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/tools` in Flutter.

Tools offered finance checks on the active school. J15 already demonstrated 14 real import types with interruption recovery and 294 unique lessons after regeneration.

## audit-r070

[R070](fees-and-payments.md#r070)

Finance checks

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/tools/finance-checks` in Flutter.

Finance checks displayed scoped charge balances, including the waived charge. Existing Rust payment, reversal and ledger totals agree.

## audit-r071

[R071](teachers-and-assignments.md#r071)

Assignment hub

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/configuration/tools/teacher-assignments` in Flutter.

The teacher and class assignments loaded, including Physique-Chimie. The original live test saved and removed both trial subject assignments.

## audit-r073

[R073](fees-and-payments.md#r073)

Finance entry

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance?drop=1` in Flutter. The final address was `/finance/fees`.

The legacy entry removed the stale query and opened the nine-fee catalog.

## audit-r074

[R074](fees-and-payments.md#r074)

Billing list

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/billing` in Flutter.

The live billing table included the pending laboratory charge. Earlier Rust writes covered fee assignment, reminder batches and the seven successful document requests.

## audit-r075

[R075](fees-and-payments.md#r075)

Charge overview

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/billing/ci-svc-s2-tuition` in Flutter.

The specific tuition charge showed the pupil, installments and accepted terms. The prior Rust payment, credit release, reallocation, reduction, waiver and cancellation checks cover writes.

## audit-r076

[R076](fees-and-payments.md#r076)

Charge history

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/billing/ci-svc-s2-tuition/history` in Flutter.

The charge-specific settlement query returned dated ledger history. The original allocation and reversal workflow verified the changed entries.

## audit-r077

[R077](fees-and-payments.md#r077)

Applied payments

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/billing/ci-svc-s2-tuition/payments` in Flutter.

Rust returned the same tuition settlement with its bank transfer and receipt action. The existing receipt issuance returned 200.

## audit-r078

[R078](fees-and-payments.md#r078)

Fee catalog

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/fees` in Flutter.

Nine fees loaded with transport actions. The original seeded fee creation, update, archive and reactivation were read back on Rust.

## audit-r080

[R080](fees-and-payments.md#r080)

Payment ledger

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/payment` in Flutter.

The payment list included a recorded transfer. Prior cash, refund, reversal, receipt, settlement and filter checks persisted on Rust.

## audit-r081

[R081](fees-and-payments.md#r081)

Legacy reconciliation

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/finance/reconciliation?status=all&view=a&view=b` in Flutter. The final address was `/configuration/tools/finance-checks?status=all&view=a&view=b`.

The alias retained status and both view values and displayed the waived charge on Finance checks.

## audit-r083

[R083](notifications-and-communications.md#r083)

Announcements

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/announcements` in Flutter.

The seeded list was empty before authoring. The original live owner-only publication and inbox receipt check covers the lifecycle.

## audit-r083d

[R083D](notifications-and-communications.md#r083d)

Verify an announcement through its direct link and reload.

**Passed on Rust 14982** · [Test](../tool/live/communications.mjs)

Created a synthetic draft in Rust and opened the matching detail in Flutter without sending it.

Edit was available for the draft. Reload returned the saved body. The earlier isolated owner-only scenario covers targeting, publish, archive and removal.

## audit-r087

[R087](family-feedback.md#r087)

Campaigns

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/family-feedback` in Flutter.

The seeded draft appeared for five classes. Prior creation and preview checks ran on Rust.

## audit-r088

[R088](family-feedback.md#r088)

Campaign default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/family-feedback/ff-campaign-sch-edaya-ci-cocody` in Flutter. The final address was `/school/family-feedback/ff-campaign-sch-edaya-ci-cocody/setup`.

The base campaign opened Setup and displayed the correct frozen question list.

## audit-r089

[R089](family-feedback.md#r089)

Campaign audience

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/family-feedback/ff-campaign-sch-edaya-ci-cocody/audience` in Flutter.

The campaign audience preview showed 210 eligible places across the selected classes before activation.

## audit-r090

[R090](family-feedback.md#r090)

Review submitted comments and save a moderated summary.

**Passed on Rust 14982** · [Test](../tool/live/communications.mjs)

Opened a class campaign on the isolated worker. Ten separate guardian accounts each submitted one scored response and a comment. Closed it and saved a theme from the moderation page.

Rust returned ten comments without pupil or guardian IDs. Staff displayed the comments and the new theme persisted for the selected teacher assignment.

## audit-r091

[R091](family-feedback.md#r091)

Verify actual scores and summary publication at the privacy threshold.

**Passed on Rust 14982** · [Test](../tool/live/communications.mjs)

Published the campaign with ten independent ratings of four. Opened the aggregate Results page and checked its Rust projection.

The distribution had ten ratings at four, with suppression off. The approved summary appeared and private comments were absent from the result and the rendered page. The prior small-class check covered suppression.

## audit-r092

[R092](family-feedback.md#r092)

Campaign setup

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/family-feedback/ff-campaign-sch-edaya-ci-cocody/setup` in Flutter.

The intended template and all three questions appeared on Setup. Prior live actions cover editing, scheduling, opening, cancellation and closing.

## audit-r093

[R093](guardians-and-students.md#r093)

Guardian directory

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/guardians` in Flutter.

The guardian directory contained 21 records. The prior creation and filtered versus selected export checks used synthetic Rust records.

## audit-r094

[R094](guardians-and-students.md#r094)

Guardian record

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/guardians/ci-g1` in Flutter.

The linked guardian loaded with report and attendance preferences. The prior Rust run covers edits, linking, invitation actions, photo and deletion.

## audit-r096

[R096](notifications-and-communications.md#r096)

School messages

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/messages` in Flutter.

The fresh school opened with an empty message queue. The earlier seeded two-actor checks covered school and teacher filters and unread counts.

## audit-r096d

[R096D](notifications-and-communications.md#r096d)

Verify a cross-account reply and resolution.

**Passed on Rust 14982** · [Test](../tool/live/communications.mjs)

A separate guardian opened a school conversation. Staff read the original question, replied and marked it resolved in Flutter.

Both commands succeeded. Reload showed the saved reply and Resolved status, and no longer offered the resolve action. The original concurrent-reply test verifies conflict recovery.

## audit-r097

[R097](staff-and-access.md#r097)

Staff directory

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/staff` in Flutter.

The staff directory loaded the seeded team. The previous registration and assignment retry confirmed a single persisted staff record.

## audit-r098

[R098](staff-and-access.md#r098)

Staff default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/staff/ci-st5?tag=a&tag=b` in Flutter. The final address was `/school/staff/ci-st5/profile?tag=a&tag=b`.

The bare staff ID retained both filter values and opened the correct staff profile.

## audit-r099

[R099](staff-and-access.md#r099)

Former assignment tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/staff/ci-st5/assignments?tag=a&tag=b` in Flutter. The final address was `/school/staff/ci-st5/permissions?tag=a&tag=b`.

The former assignments page preserved both tags and resolved to the staff permissions tab with its actual scope data.

## audit-r100

[R100](staff-and-access.md#r100)

Confirm the updated profile is effective for the assigned staff member.

**Passed on Rust 14980** · [Test](../tool/live/changes.mjs)

Opened the assigned member’s permissions and expanded the changed profile after saving from R051D.

The effective profile showed View student dossiers and 6ème 1. Prior live checks cover manual grants, ordering, removal and default scopes.

## audit-r101

[R101](staff-and-access.md#r101)

Staff profile

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/staff/ci-st5/profile` in Flutter.

The correct active account and invitation history loaded. Prior Rust checks covered registration, change of details, deactivation, reactivation and deletion.

## audit-r107

[R107](fees-and-payments.md#r107)

Student finances

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/students/ci-s1/finances` in Flutter.

The school statement returned the same refund and closing 60,000 balance as the class profile. The earlier Rust checks cover signed documents.

## audit-r112

[R112](teachers-and-assignments.md#r112)

Legacy teacher assignments

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened the old teacher assignments link with a subject search, teacher, class and create intent.

The canonical hub retained q=Math, class=ci-6a and teacher=ci-t1. The create intent was stripped and the assignment row loaded.

## audit-r113

[R113](teachers-and-assignments.md#r113)

Teacher directory

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/teachers` in Flutter.

The teacher directory returned five records. The original live invitation, registration, editing and removal checks remain applicable.

## audit-r114

[R114](teachers-and-assignments.md#r114)

Teacher default tab

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/teachers/ci-t1?q=Mme` in Flutter. The final address was `/school/teachers/ci-t1/profile?q=Mme`.

The bare ID reached the teacher profile and retained q=Mme. The quick login action remained untriggered.

## audit-r115

[R115](teachers-and-assignments.md#r115)

Teacher assignments

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/teachers/ci-t1/assignments` in Flutter.

The active mathematics assignment offered edit and removal. Earlier Rust evidence covers the two subject and homeroom assignments.

## audit-r116

[R116](teachers-and-assignments.md#r116)

Teacher availability

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/school/teachers/ci-t1/availability` in Flutter.

The scoped availability view was empty. Prior real writes covered weekly and one-off rules and their activation and deletion.

## audit-r119

[R119](family-feedback.md#r119)

Check a published teacher summary for an eligible class.

**Passed on Rust 14982** · [Test](../tool/live/communications.mjs)

Loaded the teacher’s family feedback tab after the ten-person campaign published.

The teacher page showed the exact approved summary and no private comment text. This complements the original suppressed result below the threshold.

## audit-r122

[R122](access-and-workspace.md#r122)

Check root routing with and without a session.

**Passed on Rust 14984** · [Test](../tool/live/admission.mjs)

Opened the root signed out, then after verifying the local owner.

Anonymous navigation reached sign-in. Returning navigation opened the dashboard and rendered Students.

## audit-r123

[R123](access-and-workspace.md#r123)

Design specimens

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/__design` in Flutter.

The debug-only reference opened its component samples. It has no school mutation workflow. The earlier release guard check remains separate.

## audit-r124

[R124](access-and-workspace.md#r124)

Account security

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/account/security` in Flutter.

Current sign-in methods and factor status loaded. The original real reauthentication, linking and return checks cover account changes.

## audit-r125

[R125](access-and-workspace.md#r125)

Verify a live school creation invitation through the legacy link.

**Passed on Rust 14984** · [Test](../tool/live/admission.mjs)

Routed a new fixture invitation through account_linking with its token in the fragment and confirmed acceptance in Flutter.

The canonical invitation opened and the authenticated creation flow reached onboarding. Exactly one claim completed.

## audit-r126

[R126](access-and-workspace.md#r126)

Invitation entry

**Passed on Rust 14980** · [Test](../tool/live/routes.mjs)

Opened `/invite` in Flutter.

The link-free invitation displayed delivery instructions and sign-in. No invitation was redeemed.

## audit-r128

[R128](access-and-workspace.md#r128)

Verify the sign-in flow against Rust.

**Passed on Rust 14984** · [Test](../tool/live/admission.mjs)

Used a wrong OTP and the real local test OTP. Checked signup, portal guidance, support and reload.

The invalid code was rejected. The correct code opened Staff and the authenticated workspace survived reload.

## audit-r129

[R129](access-and-workspace.md#r129)

Verify demo identity selection and admission.

**Passed on Rust 14984** · [Test](../tool/live/admission.mjs)

Chose a demo account, backed out and selected the owner again. Completed authentication with Rust.

No write occurred during account selection. A fresh owner session reached the school workspace.

## audit-r130

[R130](access-and-workspace.md#r130)

Verify school creation and recovery after an uncertain response.

**Passed on Rust 14984** · [Test](../tool/live/admission.mjs)

Registered a new local account, accepted the invitation from R125 and completed setup. Dropped the first successful provision response and retried.

Rust returned 200 for the first save. The identity and request were reused. Reload preserved the completed school and dashboard.
