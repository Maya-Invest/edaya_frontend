# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

Guardians use EDAYA on Android and iOS phones and tablets to follow a child's school life. A family may have children at several schools, each with a separate enrollment history.

## Product Purpose

Help a guardian understand what is happening today, see what needs attention and act for the correct child. Home connects the day's sessions with progress, results, fees, messages, school notices and the child's record.

## Operating Context

A guardian can switch children, schools and enrollment years. Keep that context visible and prevent stale information from a previous selection appearing under the new one. Use the school's calendar and time zone when showing sessions and attendance.

## Capabilities and Constraints

Only authorized child records and family-visible information belong here. Respect publication and privacy rules for marks and comments. Keep the outcomes of payments, communications and document actions consistent with the current implementation and the [Guardian workspace contract](../../docs/specs/guardian-v2-workspace-spec.md).

## Brand Commitments

Keep EDAYA's shared identity on both platforms. Use warm, concise French-first language with English equivalents. Follow the [design language](../../docs/specs/design-language-spec.md) and [shared component registry](../../docs/specs/shared-components-spec.md).

## Evidence on Hand

Use the [app guide](README.md), [feature source](lib/features/), [tests](test/) and synthetic family demo for review. The [workspace guide](../../README.md) describes the available device captures and demo inspection tools.

## Product Principles

- Always identify whose record and which year the family is viewing.
- Distinguish provisional results from published records and a missing grade from zero.
- Distinguish unavailable information from a day with no events or fees due.
- Keep private records and staff-only feedback out of family views.

## Accessibility & Inclusion

Review both iOS and Android conventions while retaining EDAYA's shared identity. Check VoiceOver and TalkBack labels, 48 dp touch targets, light and dark modes, and 200% text. Keep names, results and actions understandable in French and English on phones and tablets.
