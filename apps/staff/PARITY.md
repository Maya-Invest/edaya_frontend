# Parity with the Svelte Staff app

Compared with `edaya_frontend_legacy/apps/webapp`. Every page has a place here, and old addresses redirect to it with their filters. The API calls of the two apps were also compared one by one: nothing Svelte can do is missing.

## Where each page went

| Svelte | Here |
| --- | --- |
| `/login`, `/invite`, `/account_linking`, `/support` | The same addresses |
| `/onboarding` | School, structure, staff and review, with the draft kept between visits |
| `/dashboard` | **Today**: what is late or waiting first, then the next seven days, figures and classes |
| `/account/*` | Account, security, notifications and inbox |
| `/classes/:id/*` | One class, with students, timetable, attendance, assessments, teaching and report cards as tabs |
| `/classes/:id/timetable/:lesson/*` | The lesson opens beside the week, with its register and lesson log. The Attendance tab of a class that marks each lesson lists the week's started lessons, with the rolls nobody took |
| `/classes/:id/evaluations/:id/*` | Marks, details and history of one assessment |
| Student record, under a class or the school | One record with profile, class and subjects, attendance, marks, report card, incidents, finances and documents |
| `/school/guardians`, `/school/teachers`, `/school/staff` | A list with the record beside it. Rights are a tab of the staff record |
| `/school/messages`, `/school/announcements`, `/school/family-feedback`, `/school/calendar` | The same addresses |
| `/school/events` | Incidents |
| `/school/corrections`, `/school/marks-review` | One queue of corrections, filtered by kind |
| `/school/administration` | Preferences and ownership, in Set-up |
| `/finance/fees`, `/finance/billing`, `/finance/payment` | The same addresses. Payments and history are part of the bill. [Check an interrupted payment or refund](README.md#check-payment-recovery) before entering another. |
| `/configuration/*` | Set-up: its sections stay on the left, in the order a school prepares its year |
| `/configuration/tools` | Imports and Make timetables are in the menu, in five and six steps. Make timetables shows its lessons before it writes any. Teachers are named in the class's Teaching tab, and Today and Classes show where one is missing. Finance checks are in Billing, at `/finance/checks` |
| `/__design` | Not carried over. It was a page for developers |

## What was added

All of it uses the current API.

- Search anywhere with Ctrl K, for people and pages.
- A short card for any name inside another record, without leaving the page.
- Absence excuses from every class in one list.
- Leaving an unsaved form asks first, in every form.
- Deleting a class that has no students.
- Dark mode on every page, and layouts that hold on a phone with text twice as large.

## What was left out

Three calls exist in the Svelte code but no Svelte page uses them: promoting a student, deleting a class group through its old command, and downloading a bundle of documents. Class deletion was added through the current command. The other two were not.

## What the API does not allow yet

| Gap | What the app does |
| --- | --- |
| A student without marks has an average of 0 | Shows “—” when there are no marks |
| Calendar events never return their hours or place, so saving an edit erases them | Warns before the edit |
| The title given when planning a lesson is ignored | Asks for one only for an assessment in class |
| The staff inbox needs a right to read communications. Svelte shows its link to everyone and the page fails | Hides the link without that right |
| Nobody can approve a correction of their own marks | Does not offer the decision to the person who asked |
| Weekly timetables and teacher unavailability are stored as UTC clock times | Converts them to the hours of the school |
| Some finance lists return names as “First Last”, other lists as “Last First” | Shows each name as received |

## A server fault that blocks publishing

Publishing a report card answers with a server error (500) when the student has a photo, when the school has a logo, crest, stamp or signature, or when a teacher of the class has a signature. The app's request is correct.

The backend publishes inside the database of the school year, then looks up those images in an `attachments` table that exists only in the database of the school. The whole publication is undone. The code on staging is the same, though staging itself was not tried.

With that one lookup answered “no image” on a disposable copy of the server, 24 of the 28 demo drafts were published. The other four were rightly refused because their marks were not submitted. The backend branch `edaya/report-card-publication` fixes it without an API change. On a disposable copy, the version staging runs refused 24 drafts with a 500. After switching to the fixed version over the same data, all 24 were published and their PDFs generated. **Staff needs that fix deployed before it can rely on publishing.**
