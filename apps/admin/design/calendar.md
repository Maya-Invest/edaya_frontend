# Calendar and date controls

## Choose the right surface

- **DeskCalendar** wraps Syncfusion SfCalendar for browsing events. Use it when a day, an event or a time interval is the subject. Select Month for a distribution across dates and Week for time and duration.
- **DateRangeDialog** wraps SfDateRangePicker for filtering Admin data. It returns civil bounds to the caller’s draft. Keep using Filter to commit the query. Presets, manual entry, cancellation and reset must agree.
- **Recurring period configuration** is a separate editing pattern. Use a date-free week with a private rendering anchor. Never send that date to the server. The editor behaviors below are requirements for a future editing surface, outside the read-only browsing component.

## Event contract

Provide the selected civil day, today in the displayed zone, a named zone label, localized copy, view, authorized occurrences and date, view and inspection callbacks. The host owns routing and data. Keep the selected date and view durable when returning from a detail or a form. A selected day stays selected across view changes. Clamp month steps to the last valid day and week steps to seven civil dates.

Each DeskEvent needs a stable occurrence ID, a day, title, supporting detail and a semantic tone. With no minute fields the event is all day. Supply only `pointMinute` for a deadline with no duration. For an interval use minutes since midnight with start inclusive and end exclusive. Require 0 ≤ start < end ≤ 1440. Break a span into day slices before rendering and retain original bounds and source identity for inspection. Expand recurrence exceptions before display. Distinguish two occurrences of the same series.

## Staff calendar layouts

The [school calendar](../../staff/lib/features/school_calendar/school_calendar_page.dart) is a year list. Group each event once under its localized start month. Center the heading between dividers and leave 12 between panels. Use a 112 wide date tile with a prominent day and abbreviated month. For a range label both ends and put the end tile before the action menu. Show the year on both tiles across a year boundary. Below 600 available inside the panel or with enlarged text, wrap dates above the description. Pair the type icon with its translated name. Keep scope, non-school status, times, location and notes readable. Show the row menu only with management access.

The [class timetable](../../staff/lib/features/class_timetable/class_timetable_page.dart) sets `view` to Week and omits `onView`. The range button opens the host date picker through `onPickDate`. Show all seven school dates and keep the agenda accessible under the grid or compact strip. Use the localized subject as `blockTitle` for a lesson and keep the original title in the tooltip and agenda. Show read-only school notices with `interactive: false`. Keep deadlines in the upper lane with their due time.

Display school time on the grid and in session details. A session opens its original details from either the grid or the agenda. A permitted long press and drop requests the existing move form for another open day. Keep Move available from the details page. Identify UTC in the editor when the school's zone differs. Verify both layouts with the [seeded browser journey](../../staff/tool/live/calendars.mjs).

Convert instants into the intended zone before creating civil values. Do not shift a date-only value through device-local midnight. Preserve the original instant, offset and zone for selection on a repeated hour. A zone label does not perform conversion. Reject or explicitly resolve nonexistent wall times before editing. Use UTC for platform filters. When a schedule belongs to a school, show its configured zone beside date navigation and in inspection.

## Composition and measurements

| Surface | Default | Reflow |
| --- | --- | --- |
| Header | Period heading, previous, Today, next, Month and Week, then timezone | Keep navigation and the mode pair together. Wrap complete groups. |
| Month | Monday first, six stable rows, 40 weekday header and 48 day height | At 720 content width use a 3 to 2 split with 24 gap. Below 720 place the agenda after the calendar. |
| Week | Seven day columns, each at least 112. Time axis 64. Hour height 80. | At 848 content width show the time grid. Below it use a one-week SfCalendar strip plus the selected agenda. |
| Short or enlarged view | Preserve the full day label, event count and time | Below 280 content width or when scaled 14 exceeds 16, use seven labelled dates with week navigation and a full agenda. |
| Agenda | Full localized selected date, all-day records first, then start time and ID | Keep complete text available. Never truncate the only identifier. |

Month shows a dot when a date has one or more authorized events. Announce the count and full date. Today and selection have distinct states. Adjacent-month dates use muted ink and remain selectable. Use a primary fill for selection and the matching on-primary text. Dates without events stay selectable and explain the empty result in the agenda.

The week grid starts with 08:00–16:00 and expands its scrollable hours to contain supplied events. Use a distinct all-day lane. Let Syncfusion position simultaneous events. Keep time and title legible in constrained blocks by giving start time priority. A tooltip, the agenda and event inspection provide the complete record. The header uses the supplied civil date even when the device is in another timezone. Keep all-day actions aligned under the same weekday as their timed counterparts. A missing end, a zero duration and an all-day record are different. Never create phantom time to hide invalid data.

## Inspection and interaction

Keep Previous, Today, Next, the view selector, visible dates and agenda actions reachable by keyboard. Show visible focus. Announce a new range and the selected agenda heading. Retain navigation focus on a period change and restore event focus after dismissal. Provide a keyboard route to inspect every event even if a time block is short. Respect reduced motion. Empty and busy days retain their position while data loads.

An inspection presents date, start and end or all-day state, zone, title, type, status, participants or location if permitted, and the supplied description. Provide a disclosure for long text. A simple event can use a bounded dialog. A teaching occurrence may need contextual inspection and permission-gated attendance or notes. Do not show an empty teaching section on unrelated occurrences.

For a writable calendar, keep creation available from an explicit command. Show actions only with the right grant. Edit, duplicate and delete target the original occurrence or declared series scope. Explain the difference before confirming. Preserve the visible date through save, cancellation and errors. The server decides eligibility and conflicts.

## Date range rules

Offer Today, Yesterday, last 7 and last 30 days with inclusive civil boundaries. Permit a single day. Keyboard entry uses the advertised year-month-day format and supports a missing bound where the query allows one. Reject impossible days and reversed dates. Close without changes on Cancel. Apply only after the user confirms the surrounding query. Reset paging when that query changes. Preserve precise drill-down bounds until the relevant date changes.

## Repeating weekday editor

Separate view, edit and select modes. An eligible period in selection mode exposes a persistent checkbox and no resize grip. In editing mode show grips and explicit edit and delete actions, also reachable by keyboard and touch. Keep weekday columns, hour labels and scheduled weekends. Hide empty weekend days independently. Reset scope-specific selection on a context change.

During a move, preview both endpoints while preserving duration. A resize changes the end only. Snap changes to five-minute boundaries, validate a positive same-day interval and compare against all relevant slots including breaks. Adjacent endpoints are valid. Escape, pointer cancellation or unmount drops the preview without writing. Offer exact times in a form. Serialize writes, preserve order and metadata and restore the original values on rejection. A selection gesture may seed a creation dialog. Only explicit confirmation creates the slot.

## Test cases

Review a 31st moving into February, leap day, December to January, midnight end, overlapping lessons, three short slots, an all-day event, a week with no events, a multi-day event, a recurring exception, school and browser in different zones and daylight-saving boundaries. Test long French labels, focus after closing an event, 200% text, a narrow window and a short desktop. Test loading, failure, denied access and stale data separately from empty. These are review cases, not a claim that every combination is automated.
