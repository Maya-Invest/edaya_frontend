# Notifications and communications

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R002

### 123. Personal notifications · `/account/notifications`

**Verified** · Page · [Evidence](evidence/R002.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r002](live.md#audit-r002)

Profile and notifications query, personal preferences, independent saves and return to the invoking URL.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R124](access-and-workspace.md#r124) `/account/security`

**Unlocks** [R001](notifications-and-communications.md#r001) `/account/inbox`

**Journeys** [J03](journeys.md#j03)

**Svelte** [`(app)/account/notifications/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/notifications/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/account/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/%2Blayout.svelte) · [`(app)/account/notifications/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/notifications/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0018` | `/account/notifications` | Charger préférences |
| `web.scenario.0019` | `/account/notifications` | Sauver préférences |
| `web.scenario.0247` | `/account/notifications` | Navigation directe — contenu visible |

## R041

### 124. School notifications · `/configuration/notifications`

**Verified** · Page · [Evidence](evidence/R041.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r041](live.md#audit-r041)

School notification rules, templates, status, channel settings and authorized edits.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R042](notifications-and-communications.md#r042) `/configuration/notifications/[id]` · [R040](notifications-and-communications.md#r040) `/configuration/notification-log`

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/configuration/notifications/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/notifications/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.notificationTemplates` · `SCHOOL_LIFECYCLE_MANAGE`

**authenticated-app** `account-profile`

**configuration-notifications-list** `phone-policy`, `school-language`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0167` | `/configuration/notifications` | Templates notifications école |
| `web.scenario.0212` | `/configuration/notifications` | Navigation directe — contenu visible |
| `web.scenario.0358` | `/configuration/notifications?modal=phone-policy` | Modal deep-link ?modal=phone-policy |
| `web.scenario.0360` | `/configuration/notifications?modal=school-language` | Modal deep-link ?modal=school-language |
| `web.scenario.0392` | `/configuration/notifications` | Sidebar — lien config.notificationTemplates accessible |

## R042

### 125. Notification template · `/configuration/notifications/[id]`

**Verified** · Page · [Evidence](evidence/R042.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r042](live.md#audit-r042)

Selected key, channel content, placeholders, validation, edit and return.

**Requires** [R041](notifications-and-communications.md#r041) `/configuration/notifications`

**Unlocks** None

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/configuration/notifications/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/notifications/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%2Blayout.svelte) · [`(app)/configuration/notifications/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notifications/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-notifications-detail** `edit`, `phone-policy`, `school-language`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0213` | `/configuration/notifications/[id]` | Navigation directe — contenu visible |
| `web.scenario.0359` | `/configuration/notifications/[id]?modal=edit` | Modal deep-link ?modal=edit |

## R040

### 126. Notification log · `/configuration/notification-log`

**Verified** · Page · [Evidence](evidence/R040.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r040](live.md#audit-r040)

Filter masked delivery history, distinguish accepted and delivered and check log grants.

**Requires** [R041](notifications-and-communications.md#r041) `/configuration/notifications`

**Unlocks** [R040D](notifications-and-communications.md#r040d) `/configuration/notification-log/[id]`

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/configuration/notification-log/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/notification-log/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%2Blayout.svelte) · [`(app)/configuration/notification-log/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.notificationLog` · `NOTIFICATION_LOG_READ`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.notification-log.navigation` | `/configuration/notification-log` | Navigation directe — contenu visible |
| `web.configuration.notification-log.sidebar` | `/configuration/notification-log` | Sidebar — lien config.notificationLog accessible |

## R040D

### 127. Delivery details · `/configuration/notification-log/[id]`

**Verified** · Page · [Evidence](evidence/R040D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r040d](live.md#audit-r040d)

Inspect one masked attempt and outcome without resending or exposing a secret.

**Requires** [R040](notifications-and-communications.md#r040) `/configuration/notification-log`

**Unlocks** None

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/configuration/notification-log/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/notification-log/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%2Blayout.svelte) · [`(app)/configuration/notification-log/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/notification-log/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.notification-log.record` | `/configuration/notification-log/[id]` | Navigation directe — contenu visible |

## R001

### 128. Personal inbox · `/account/inbox`

**Verified** · Page · [Evidence](evidence/R001.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r001](live.md#audit-r001)

Personal items, unread count, selection, mark read and refresh independent of other queues.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R002](notifications-and-communications.md#r002) `/account/notifications`

**Unlocks** [R001D](notifications-and-communications.md#r001d) `/account/inbox/[id]`

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/account/inbox/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/inbox/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/account/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/%2Blayout.svelte) · [`(app)/account/inbox/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/inbox/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `inbox.personal` · No catalog grant listed. Verify actual admission.

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0014` | `/account/inbox` | Liste notifications |
| `web.scenario.0015` | `/account/inbox` | Ouvrir un message |
| `web.scenario.0016` | `/account/inbox` | Marquer lu |
| `web.scenario.0245` | `/account/inbox` | Navigation directe — contenu visible |

## R001D

### 129. Inbox item · `/account/inbox/[id]`

**Verified** · Page · [Evidence](evidence/R001D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r001d](live.md#audit-r001d)

Read a delivery, retain filters and restore focus. Verify the correct recipient and read transition.

**Requires** [R001](notifications-and-communications.md#r001) `/account/inbox`

**Unlocks** None

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/account/inbox/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/inbox/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/account/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/%2Blayout.svelte) · [`(app)/account/inbox/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/account/inbox/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0017` | `/account/inbox/[deliveryId]` | Détail message sélectionné |
| `web.scenario.0246` | `/account/inbox/[id]` | Navigation directe — contenu visible |

## R096

### 130. School messages · `/school/messages`

**Verified** · Page · [Evidence](evidence/R096.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r096](live.md#audit-r096)

Separate conversation queue, unread counts, filters and teacher review grants.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile`

**Unlocks** [R096D](notifications-and-communications.md#r096d) `/school/messages/[id]`

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/school/messages/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/messages/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/messages/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/messages/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `inbox.messages` · `SCHOOL_MESSAGES_READ`, `TEACHER_MESSAGES_REVIEW`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.messaging.1` | `/school/messages` | Navigation directe — contenu visible |

## R096D

### 131. School conversation · `/school/messages/[id]`

**Verified** · Page · [Evidence](evidence/R096D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r096d](live.md#audit-r096d)

Thread, sender identity, reply, submission failure, read boundaries and return.

**Requires** [R096](notifications-and-communications.md#r096) `/school/messages`

**Unlocks** None

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/school/messages/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/messages/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/messages/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/messages/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**school-messages-detail** `reply`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.messaging.2` | `/school/messages/[id]` | Navigation directe — contenu visible |
| `web.messaging.3` | `/school/messages/[id]?modal=reply` | Modal deep-link ?modal=reply |

## R083

### 132. Announcements · `/school/announcements`

**Verified** · Page · [Evidence](evidence/R083.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r083](live.md#audit-r083)

Filter by status and audience. Create announcements with distinct author and reader permissions.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile`

**Unlocks** [R083D](notifications-and-communications.md#r083d) `/school/announcements/[id]`

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/school/announcements/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/announcements/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%2Blayout.svelte) · [`(app)/school/announcements/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.announcements` · No catalog grant listed. Verify actual admission.

**authenticated-app** `account-profile`

**school-announcements-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0069` | `/school/announcements` | Liste — filtre statut |
| `web.scenario.0070` | `/school/announcements` | Créer annonce |
| `web.scenario.0255` | `/school/announcements` | Navigation directe — contenu visible |
| `web.scenario.0309` | `/school/announcements?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0372` | `/school/announcements` | Sidebar — lien school.announcements accessible |

## R083D

### 133. Announcement details · `/school/announcements/[id]`

**Verified** · Page · [Evidence](evidence/R083D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r083d](live.md#audit-r083d)

Edit content, select and remove recipients, publish, archive and delete with confirmed outcomes.

**Requires** [R083](notifications-and-communications.md#r083) `/school/announcements`

**Unlocks** None

**Journeys** [J13](journeys.md#j13)

**Svelte** [`(app)/school/announcements/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/announcements/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%2Blayout.svelte) · [`(app)/school/announcements/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/announcements/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-announcements-detail** `create`, `edit`, `add-target`, `publish`, `archive`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0071` | `/school/announcements/[id]` | Éditer |
| `web.scenario.0072` | `/school/announcements/[id]` | Gérer cibles |
| `web.scenario.0073` | `/school/announcements/[id]` | Retirer destinataire |
| `web.scenario.0074` | `/school/announcements/[id]` | Publier |
| `web.scenario.0256` | `/school/announcements/[id]` | Navigation directe — contenu visible |
| `web.scenario.0324` | `/school/announcements/[id]?modal=edit` | Modal deep-link ?modal=edit |
| `web.scenario.0325` | `/school/announcements/[id]?modal=add-target` | Modal deep-link ?modal=add-target |
| `web.scenario.0326` | `/school/announcements/[id]?modal=publish` | Modal deep-link ?modal=publish |

## R084

### 134. School calendar · `/school/calendar`

**Verified** · Page · [Evidence](evidence/R084.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [calendar](live.md#calendar)

Month navigation, spans, locations, type filters, create, edit and delete. Check current grouping before changing the calendar.

**Requires** [R035](school-and-reference-data.md#r035) `/configuration/academic` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Unlocks** None

**Svelte** [`(app)/school/calendar/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/calendar/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/calendar/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/calendar/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.calendar` · `TIMETABLE_READ`

**authenticated-app** `account-profile`

**school-calendar** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0061` | `/school/calendar` | Liste événements |
| `web.scenario.0062` | `/school/calendar` | Filtres type |
| `web.scenario.0063` | `/school/calendar` | Créer / éditer événement |
| `web.scenario.0249` | `/school/calendar` | Navigation directe — contenu visible |
| `web.scenario.0306` | `/school/calendar?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0307` | `/school/calendar?modal=edit` | Modal deep-link ?modal=edit |
| `web.scenario.0370` | `/school/calendar` | Sidebar — lien school.calendar accessible |
