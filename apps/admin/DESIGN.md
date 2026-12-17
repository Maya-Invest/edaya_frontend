---
name: "EDAYA Flutter Admin"
description: "A compact, bilingual workspace for platform operators."
colors:
  surface: "#FFFFFF"
  navigation: "#F9FAFA"
  ink: "#1E293B"
  muted: "#5B6B82"
  primary: "#2563EB"
  on-primary: "#FFFFFF"
  selected: "#EEF3FD"
  on-selected: "#1E293B"
  divider: "#E7E9EA"
  input: "#64748B"
  focus: "#2563EB"
  error: "#B91C1C"
  neutral: "#1E293B"
  neutral-fill: "#F9FAFA"
  info: "#1D4ED8"
  info-fill: "#E0F2FE"
  success: "#15803D"
  success-fill: "#F0FDF4"
  warning: "#92400E"
  warning-fill: "#FEF3C7"
  danger: "#B91C1C"
  danger-fill: "#FEF2F2"
typography:
  metric:
    fontFamily: "Poppins"
    fontSize: "26px"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "-0.3px"
  page:
    fontFamily: "Poppins"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "-0.55px"
  section:
    fontFamily: "Poppins"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.4
    letterSpacing: "-0.25px"
  identity:
    fontFamily: "Inter"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: 1.4
    letterSpacing: "0px"
  field:
    fontFamily: "Inter"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0px"
  record:
    fontFamily: "Inter"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.45
    letterSpacing: "0px"
  control:
    fontFamily: "Inter"
    fontSize: "13px"
    fontWeight: 500
    lineHeight: 1.4
    letterSpacing: "0px"
  metadata:
    fontFamily: "Inter"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0px"
rounded:
  tag: "6px"
  control: "8px"
  panel: "8px"
  dialog: "12px"
spacing:
  micro: "4px"
  related: "8px"
  inset: "12px"
  group: "16px"
  section: "24px"
  generous: "32px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.control}"
    padding: "8px 16px"
    typography: "{typography.control}"
  button-secondary:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.control}"
    padding: "8px 12px"
    typography: "{typography.control}"
  button-text:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.primary}"
    rounded: "{rounded.control}"
    padding: "6px 8px"
    typography: "{typography.control}"
  field:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.control}"
    padding: "9px 12px"
    typography: "{typography.field}"
  destination:
    backgroundColor: "{colors.selected}"
    textColor: "{colors.on-selected}"
    rounded: "{rounded.control}"
    padding: "8px 12px"
    typography: "{typography.control}"
  status:
    backgroundColor: "{colors.success-fill}"
    textColor: "{colors.success}"
    rounded: "{rounded.tag}"
    padding: "4px 8px"
    typography: "{typography.metadata}"
  panel:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.panel}"
    padding: "16px"
    typography: "{typography.identity}"
---

# Design System: EDAYA Flutter Admin

## Overview

**Creative North Star: "The operator’s desk"**

The operator should see three things immediately. Which records are in scope? What needs attention? Which action is safe to take? Give the answer the strongest position on the page. Use the same edges for the title, scope, tools and results so the eye can move straight down to the work.

A light, quiet sidebar frames one continuous surface. EDAYA blue identifies the next action and the current location. Compact rows make comparison easy. French names, longer organization labels and larger type must still fit. Keep the same order and emphasis in dark mode.

**Key Characteristics:**
- A fixed starting edge across sections and routes.
- Thin rules between groups, with open space inside groups.
- Poppins for orientation and Inter for work.
- One visible identity, one clear action and a recoverable way back.

## Colors

Blue directs attention. Slate carries the information. Use the current ColorScheme and the DeskColors extension. The full paired light and dark values live in [tokens](design/tokens.json).

### Primary
- **EDAYA blue** (#2563EB) with white text for the leading action. In dark mode use #60A5FA with #0F172A.
- **Selected** (#EEF3FD) with #1E293B for navigation. In dark mode use #25354E with #60A5FA. Include a selected state in semantics.

### Neutral
- **Paper** (#FFFFFF) for content and #F9FAFA for navigation and table headings. In dark mode use #1E293B and #273244.
- **Ink** (#1E293B) for names, totals and labels. **Muted slate** (#5B6B82) for secondary data. In dark mode use #F1F5F9 and #CBD5E1.
- **Divider** (#E7E9EA) separates existing groups. Use #64748B for editable boundaries. Their dark counterparts are #404A59 and #94A3B8.

### Meaning
Use neutral for a category or unknown state, info for progress, success for a verified outcome, warning for an item requiring attention and danger for a failed or harmful outcome. Pair every fill with its named ink and a localized label. Assign meaning in the feature. Never infer success from the presence of a record. Respect the optional Material palette through the same theme API.

**The contrast rule.** Check foreground against its actual composited background. Require 4.5 to 1 for regular text and 3 to 1 for meaningful boundaries, large text and focus indicators. Keep decorative dividers out of that job.

## Typography

Use bundled Poppins for headings and Inter for UI and data, with platform sans-serif fallbacks for missing glyphs. Use sentence case and preserve proper names and accents. Set role styles through Theme.of(context).textTheme. The numbers below are logical pixels at default scale.

### Hierarchy
- **Metric** displaySmall, Poppins 600, 26, line height 1.3, tracking −0.3. Use tabular figures and an adjacent period label.
- **Page** headlineLarge, Poppins 600, 22, 1.3, −0.55. One semantic heading for the route.
- **Section** titleLarge, Poppins 600, 16, 1.4, −0.25. Dialog titles use 18.
- **Identity** titleMedium, Inter 600, 14, 1.4. **Field** bodyLarge, Inter 400, 14, 1.5.
- **Record** bodyMedium, Inter 400, 13, 1.45. **Control** labelLarge, Inter 500, 13, 1.4.
- **Metadata** bodySmall, Inter 400, 12, 1.5. Reserve for supporting details. Use zero tracking on Inter.

## Layout

Use a 4 unit rhythm. Keep 4 between an identity and a detail, 8 among related controls, 12 inside cells, 16 between the heading and work, 24 between sections and 32 between major columns. Use the nearest role based on relationship. Never accumulate two outer gutters.

DeskPage owns the viewport inset of 16 below 600 and 24 from 600. Center work at up to 1440 and reading pages at up to 800. Cap a single form at 512. Place refresh next to the title. Align the primary action to the far edge or stack it below the title when content is under 600 or scaled 14 exceeds 16.

Choose navigation by window. From 944 use the 240 sidebar. From 720 through 943 use the 64 rail only with at least 800 height. Otherwise use the drawer. Choose internal layouts by remaining width. Use 804 for the overview split. Keep attention before history when stacked.

**The alignment rule.** Measure the first visible letter, the hit area and the surrounding boundary separately. Align section edges with section edges, then inset row labels and values equally. Check both sides of each breakpoint.

## Elevation & Depth

On the three [layered Staff workspaces](design/contracts.md#layered-workspaces), separate zero-elevation panels from the canvas with tonal contrast. Keep overlays visually distinct.

Use flat surfaces, a subtle navigation tint and 1 unit rules. Keep ordinary panels at zero elevation. A popup menu uses Material elevation 5 with the scheme shadow at 24% opacity and a fine border. Dialogs use the modal barrier. Keep overlay focus within the active task, then return it to the opener.

Use 150 ms for local feedback and 200 ms for disclosure with ease-out cubic. Use Desk.motion for custom transitions. Respect reduced motion and avoid entrance sequences on frequent navigation.

## Shapes

Use radii of 6 for compact tags, 8 for fields, actions and panels, and 12 for dialogs. Keep grid lines square. Use circular shapes for avatars. Clip art to its region and keep focus rings visible. Use the supplied horizontal logo on the wide shell and the supplied symbol in constrained navigation. Choose the white asset on dark surfaces and retain the logo widget’s clear space.

## Components

### Navigation and actions
Use the [Flutter Web app shell](../../docs/specs/app-shell-spec.md) to choose the page, inspection, dialog or task. Keep the authorized destination, committed query and return target stable through resize and related-record navigation.

Use AdminNavigation with one selected destination, the authorized page finder and account tools at the foot. Include tooltips for rail icons. Prefer standard Material icons at 18 for commands. Use one filled action per task with a 36 minimum face, 16 horizontal and 8 vertical padding. Use outlined companions with 12 horizontal padding and text actions within rows. Preserve padded 48 targets for standalone commands. Use restrained ink feedback on hover and press, visible keyboard focus, and null callbacks for disabled controls.

**The section rule.** Keep a single row of tabs while all authorized labels fit. Otherwise use a single-open accordion with the current section expanded. Retain its URL, focus and state when the layout changes.

**The text priority rule.** As text grows, drop shortcut hints, decorative icons, repeated language codes and duplicate placeholders in that order. Keep labels, values, errors, language access and actions readable in English and French.

### Input and filters
Use persistent field labels for editors. Fields have a 48 minimum, 12 by 9 padding, a 1 unit outline and 2 unit primary focus. Place help or errors 4 below the outline. Use 12 between field groups and 24 between sections. Pin editor dialog actions below a scrollable body, with 12 vertical padding and 8 between buttons. DeskSearch accepts Enter and the submit button. A typical search takes 256. DeskGroup wraps with 8 gaps. DeskToolbar reserves trailing space for column selection. Keep primary search visible. Group secondary list filters in one popup anchored to Filters. Show a count of applied filters on the trigger and provide reset inside the popup. External-label forms align the action with the field face. Align the count with the start of the first identity group. See [component contracts](design/contracts.md).

### Tags and panels
DeskStatus is read-only with 8 by 4 padding. Use a selectable chip with an accessible selected state for a filter. DeskPanel groups a distinct task with 16 padding and 12 gaps. Use DeskDisclosure for occasional setup. Show the effective scope while closed and expand it for active setup work. Keep plain sections flat. Align short settings to the trailing edge when every pair fits. If one row requires stacking, stack every row in that group. For inspection facts, also stack below 480 of local width.

### Calendar
Use DeskCalendar with SfCalendar for month, week and day inspection. Provide civil dates, scoped events and a visible timezone. Keep the 40 weekday header, 48 day rows, 64 time axis and 80 per hour. Split month and agenda from 720 content width. Reserve at least 848 for the week time grid. Use the compact strip and full selected-day agenda below that. Use SfDateRangePicker for date filters. Follow the [calendar contract](design/calendar.md).

### Records
Use DeskDataGrid with Syncfusion SfDataGrid by default. Use AdminGrid with a 40 header, 52 single-line or 72 detailed rows and 12 side insets. Declare the column roles once. Use the same height across the directory, including after filtering. Set Inter 12 medium headings, 13 semibold identities, 13 regular values and 12 regular supporting text. Leave 4 between stacked lines or badges. Align the first header and record count with the leading edge of the identity group. When present, a 28 px avatar starts there and the text follows after 8 px. Keep identity first and authorized commands last. Omit the action column for a fully read-only collection. Provide a dedicated lookup panel for a task that starts with one verified identifier.

**The column rule.** Check both a 132 average per visible column and the sum of content minima. Protect identifiers, status pairs, date and UTC time, and the 128 action area when present. Switch to labelled records when either check fails or 14 scales above 16. Give Requests and Failures separate numeric sorts. Right-align numeric values and put the indicator before the heading. Keep active direction visible. Reveal neutral indicators on touch, hover or keyboard focus.

**The loading rule.** Always load subsequent records automatically near the end of a list. Preserve position, identity and existing rows during append and retry. Show the loaded count, a total only when known and an end state. Omit page controls. Qualify local sorting as “Loaded records only” while results are partial.

## Do's and Don'ts

### Do:
- **Do** align heading, controls, results and empty states to one content frame.
- **Do** keep a record name visible through sorting, editing and confirmation.
- **Do** check English and French at 320, 951 and 1440 and with 200% text.
- **Do** keep measured zero distinct from unavailable data.

### Don't:
- **Don't** put each metric in a raised card or wrap a grid in a second panel.
- **Don't** shrink text, hide the row action or clip the only identifier to fit a column.
- **Don't** encode a decision with a color, tooltip or hover alone.
- **Don't** bring school or academic-year selection into the platform shell.
