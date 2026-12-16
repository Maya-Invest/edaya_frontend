# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

School staff work within a school and, when relevant, an academic year. A platform operator account or a family or teaching portal profile alone grants no Staff access.

## Product Purpose

Help staff find a person, inspect an authorized school record, complete permitted work and return to the same results.

## Operating Context

The school and year follow the user across pages. Class, term, query, sort and selection are local to the work in progress. The user may follow a guardian from a student or open the same record directly. Keep the right return path for each entry.

## Capabilities and Constraints

The [source review](../../docs/reference/staff-pre-port.md) and [current implementation](README.md) distinguish the intended migration from working features. Use the generated Rust client and Levit 0.2.0. Recheck actor, grants, scope and stale replies. Use synthetic data for review.

## Brand Commitments

Use the [Admin EDAYA Design Pack](../admin/DESIGN.md), [component contracts](../admin/design/contracts.md) and [web library](../../packages/edaya_web_design/lib/edaya.dart). Follow the [Staff profile](../../docs/specs/staff-shell-spec.md) for workspace structure.

## Evidence on Hand

See the [browser journey](tool/browser.mjs) and [widget tests](test/staff_test.dart).

## Product Principles

- Show the school and year once and make local filters distinct.
- Keep facts selectable. Only show fields when someone can enter or edit data.
- Open one inspection region. Use bounded dialogs for short tasks and workspace pages for long ones.

## Accessibility & Inclusion

Support French and English. Preserve actions at narrow widths and enlarged text, include named controls, and verify focus and Escape through the full inspection journey.
