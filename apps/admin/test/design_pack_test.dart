import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:edaya_admin/design/edaya.dart';
import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String hex(Color color) {
  expect(color.a, 1);
  return '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Map<String, String> palette(ColorScheme c) => {
  'surface': hex(c.surface),
  'navigation': hex(c.surfaceContainerLow),
  'ink': hex(c.onSurface),
  'muted': hex(c.onSurfaceVariant),
  'primary': hex(c.primary),
  'on-primary': hex(c.onPrimary),
  'selected': hex(c.selectionFill),
  'on-selected': hex(c.selectionInk),
  'divider': hex(c.outlineVariant),
  'input': hex(c.outline),
  'focus': hex(c.primary),
  'error': hex(c.error),
  for (final tone in DeskTone.values) ...{
    tone.name: hex(c.tone(tone).ink),
    '${tone.name}-fill': hex(c.tone(tone).fill),
  },
};

Map<String, Object?> role(TextStyle style) => {
  'fontFamily': style.fontFamily!.split('/').last,
  'fontSize': style.fontSize,
  'fontWeight': style.fontWeight!.value,
  'lineHeight': style.height,
  'tracking': style.letterSpacing ?? 0,
};

Map<String, Object> snapshot() {
  final light = edayaWebTheme(dark: false);
  final type = light.textTheme;
  return {
    'version': Desk.version,
    'units': 'Flutter logical pixels at default text scale',
    'light': palette(light.colorScheme),
    'dark': palette(edayaWebTheme(dark: true).colorScheme),
    'type': {
      'metric': role(type.displaySmall!),
      'page': role(type.headlineLarge!),
      'section': role(type.titleLarge!),
      'identity': role(type.titleMedium!),
      'field': role(type.bodyLarge!),
      'record': role(type.bodyMedium!),
      'control': role(type.labelLarge!),
      'metadata': role(type.bodySmall!),
    },
    'space': {
      'micro': Desk.micro,
      'related': Desk.related,
      'inset': Desk.inset,
      'group': Desk.group,
      'section': Desk.section,
      'generous': Desk.generous,
    },
    'radius': {
      'tag': Desk.tagRadius,
      'control': Desk.controlRadius,
      'panel': Desk.panelRadius,
      'dialog': Desk.dialogRadius,
    },
    'size': {
      'target': Desk.target,
      'actionFace': Desk.actionFace,
      'field': Desk.field,
      'icon': Desk.icon,
      'search': Desk.search,
      'facet': Desk.facet,
      'calendarCell': Desk.calendarCell,
      'timeAxis': Desk.timeAxis,
      'dayColumn': Desk.dayColumn,
      'hour': Desk.hour,
      'tableHead': Desk.tableHead,
      'row': Desk.row,
      'detailedRow': Desk.detailedRow,
      'column': Desk.column,
      'actions': Desk.actions,
      'maxPage': Desk.maxPage,
      'maxReading': Desk.maxReading,
      'maxForm': Desk.maxForm,
      'rail': Desk.rail,
      'sidebar': Desk.sidebar,
    },
    'breakpoints': {
      'phone': Desk.phone,
      'rail': Desk.railAt,
      'railHeight': Desk.railHeight,
      'sidebar': Desk.sidebarAt,
      'overviewContent': Desk.split,
      'weekWidth': Desk.weekWidth,
      'monthSplit': Desk.monthSplit,
    },
    'motionMs': {
      'quick': Desk.quick.inMilliseconds,
      'standard': Desk.standard.inMilliseconds,
    },
  };
}

void main() {
  test('Published design tokens match the Flutter implementation', () {
    final file = File('design/tokens.json');
    final actual = snapshot();
    if (const bool.fromEnvironment('UPDATE_DESIGN_PACK')) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(actual)}\n',
      );
    }
    expect(
      jsonDecode(file.readAsStringSync()),
      actual,
      reason: 'Follow design/README.md to regenerate and review the pack.',
    );
  });

  for (final dark in [false, true]) {
    for (final branded in [false, true]) {
      test(
        'Text, status and boundary contrast dark=$dark branded=$branded',
        () {
          final c = edayaWebTheme(dark: dark, branded: branded).colorScheme;
          void check(Color ink, Color bg, [double ratio = 4.5]) {
            final a = ink.computeLuminance(), b = bg.computeLuminance();
            expect(
              (math.max(a, b) + .05) / (math.min(a, b) + .05),
              greaterThanOrEqualTo(ratio),
              reason: '${hex(ink)} on ${hex(bg)}',
            );
          }

          check(c.onPrimary, c.primary);
          check(c.selectionInk, c.selectionFill);
          check(c.primary, c.surface);
          check(c.onSurfaceVariant, c.surfaceContainerLow);
          check(c.onSurface, c.surface);
          check(c.outline, c.surface, 3);
          for (final role in DeskTone.values) {
            check(c.tone(role).ink, c.tone(role).fill);
          }
          if (branded) {
            expect(
              c.primary,
              dark ? EdayaTokens.darkPrimary : EdayaTokens.lightPrimary,
            );
          }
        },
      );
    }
  }

  test('Navigation and collection thresholds use independent axes', () {
    expect(Desk.navigation(const Size(719, 900)), DeskNavigation.drawer);
    expect(Desk.navigation(const Size(720, 799)), DeskNavigation.drawer);
    expect(Desk.navigation(const Size(720, 800)), DeskNavigation.rail);
    expect(Desk.navigation(const Size(943, 900)), DeskNavigation.rail);
    expect(Desk.navigation(const Size(944, 900)), DeskNavigation.sidebar);
    expect(Desk.showGrid(659, 5, TextScaler.noScaling), isFalse);
    expect(Desk.showGrid(660, 5, TextScaler.noScaling), isTrue);
    expect(Desk.showGrid(1600, 5, const TextScaler.linear(2)), isFalse);
  });

  test(
    'Directory widths follow the column roles and reserve the action area',
    () {
      const fields = [
        ('Case', DeskField.detail),
        ('School', DeskField.identifier),
        ('Status / priority', DeskField.pairedStatus),
        ('Actions', DeskField.actions),
      ];
      DeskGridLayout layout(double width) =>
          DeskGridLayout(fields, width, TextScaler.noScaling);
      expect(layout(655).fits, isFalse);
      expect(layout(656).fits, isTrue);
      expect(layout(663).widths, [177, 182, 176, 128]);
      expect(
        DeskGridLayout(fields, 663, const TextScaler.linear(1.1)).fits,
        isFalse,
      );
      final readOnly = DeskGridLayout(
        fields.take(3).toList(),
        663,
        TextScaler.noScaling,
      );
      expect(readOnly.widths.reduce((a, b) => a + b), closeTo(663, .001));
      final hidden = DeskGridLayout(
        fields,
        663,
        TextScaler.noScaling,
        hidden: const {1},
      );
      expect(
        hidden.widths[0] + hidden.widths[2] + hidden.widths[3],
        closeTo(663, .001),
      );
      expect(hidden.widths[3], Desk.actions);
    },
  );

  testWidgets('Shared page edges, reading order and target sizes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [390.0, 951.0, 1440.0, 1800.0]) {
      tester.view.physicalSize = Size(width, 840);
      await tester.pumpWidget(
        MaterialApp(
          theme: edayaWebTheme(dark: false),
          home: Scaffold(
            body: SingleChildScrollView(
              child: DeskPage(
                title: 'People',
                primary: FilledButton(
                  onPressed: () {},
                  child: const Text('Add'),
                ),
                body: const DeskPanel(children: [Text('Directory')]),
              ),
            ),
          ),
        ),
      );
      final title = tester.getRect(find.text('People'));
      final panel = tester.getRect(find.byType(DeskPanel));
      final button = tester.getRect(find.byType(FilledButton));
      expect(title.left, panel.left);
      expect(
        panel.left,
        math.max(Desk.gutter(width), (width - Desk.maxPage) / 2),
      );
      expect(button.height, greaterThanOrEqualTo(44));
      if (width == 390) {
        expect(button.top, greaterThan(title.bottom));
      } else {
        expect(button.right, panel.right);
      }
      expect(panel.top, greaterThanOrEqualTo(button.bottom + Desk.group));
    }
  });

  test('Pack stays independent of Admin state, routes and services', () {
    for (final file
        in [
              Directory('lib/design'),
              Directory('../../packages/edaya_web_design/lib'),
            ]
            .expand((dir) => dir.listSync(recursive: true))
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final src = file.readAsStringSync();
      for (final uri in RegExp(
        r"""(?:import|export) ['"]([^'"]+)""",
      ).allMatches(src).map((m) => m[1]!)) {
        expect(
          uri.startsWith('package:flutter/') ||
              (file.path.startsWith('lib/design/') &&
                  uri.startsWith('package:edaya_web_design/')) ||
              uri == 'package:edaya_shared/design.dart' ||
              uri == 'package:syncfusion_flutter_calendar/calendar.dart' ||
              uri == 'package:syncfusion_flutter_datagrid/datagrid.dart' ||
              uri == 'package:syncfusion_flutter_core/theme.dart' ||
              uri.startsWith('dart:') ||
              (!uri.contains(':') && !uri.contains('..')),
          isTrue,
          reason: '${file.path} imports $uri',
        );
      }
    }
  });
}
