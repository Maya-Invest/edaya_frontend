# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

EDAYA platform operators use this Flutter Web application in a browser. Their identity and access come from platform permissions, independently of school membership or academic year.

## Product Purpose

Help operators inspect platform activity, investigate school and delivery issues, and make authorized changes. Operators need to understand which organization, school or account is affected and to verify the outcome.

## Operating Context

Operators move between the overview, schools and organizations, operators, integrations, settings, support and activity records. Preserve URL selection, filters and pagination when inspecting details. Report delivery periods using UTC day boundaries.

## Capabilities and Constraints

Use the current Flutter [routes and grants](lib/routing/routes.dart) and [feature implementations](lib/features/). Respect permission checks, revision-aware submissions and privacy boundaries. For visual reviews, use synthetic data and inspect rendered Flutter screens alongside the Dart source.

## Brand Commitments

Preserve EDAYA's shared identity, operator preferences and French and English workflows. Use the [EDAYA Design Pack](DESIGN.md) and [page recipes](design/patterns.md). Apply the Admin Web provisions of the [design language](../../docs/specs/design-language-spec.md) and [component registry](../../docs/specs/shared-components-spec.md).

## Evidence on Hand

See the [app guide](README.md), [browser review evidence](READINESS.md) and [tests](test/). Check current output at compact and desktop widths when reviewing a change.

## Product Principles

- Identify the affected account or organization before an action.
- Keep each action attached to its record through sorting and filtering.
- Distinguish unavailable outcomes from measured zero counts.
- Make the scope and outcome of each authorized change clear.

## Accessibility & Inclusion

Support keyboard navigation and accessible sorting, focus and action labels. Preserve record identity and essential actions on compact screens and at increased text sizes. Use labels and markers alongside color for delivery outcomes in both languages.
