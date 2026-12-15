# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

Subject and homeroom teachers use EDAYA on Android and iOS phones and tablets. A teacher may move between campuses, classes and subjects or hold both teaching roles.

## Product Purpose

Help teachers see the current session and outstanding work, complete classroom records and communicate with families. Teachers need to know which class they are working in and whether the school has received their changes.

## Operating Context

Teachers start from Accueil, check their timetable, take attendance, update the logbook, record marks and prepare report comments. Keep the relevant class, subject and school year clear. Preserve local work during interruptions and distinguish offline changes from synchronized records.

## Capabilities and Constraints

Respect assignments, grants and the [Teacher shell contract](../../docs/specs/teacher-shell-spec.md). Attendance choices remain drafts until the complete synchronized roster is submitted. Show pending corrections separately from official results. Preserve existing submission, approval and recovery behavior.

## Brand Commitments

Preserve EDAYA's shared identity on both platforms. Use brief, task-specific French-first wording with English equivalents. Follow the [design language](../../docs/specs/design-language-spec.md) and [shared component registry](../../docs/specs/shared-components-spec.md).

## Evidence on Hand

Use the [app guide](README.md), [feature source](lib/features/), [tests](test/) and the synthetic teaching demo for realistic subject and homeroom scenarios. The [workspace guide](../../README.md) describes device inspection and review captures.

## Product Principles

- Tie each action to the correct assignment, session and pupil.
- Make outstanding work and the next action easy to find during a lesson.
- Keep drafts, pending requests and official records distinguishable.
- Preserve the teacher's place when returning to a roster or interrupted task.

## Accessibility & Inclusion

Check iOS and Android conventions, VoiceOver and TalkBack, 48 dp touch targets and 200% text. Convey attendance and synchronization states in words. Keep names, counts and submission controls reachable in both languages, on phones and tablets, in light and dark modes.
