import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('workspace keeps surfaces distinct (dark: $dark)', (
      tester,
    ) async {
      final theme = edayaWebTheme(dark: dark);
      var opens = 0;
      const title = 'Coordonnées officielles';
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 288,
                child: DeskWorkspace(
                  child: ListView(
                    children: [
                      DeskSection(
                        title: title,
                        onOpen: () => opens++,
                        children: const [],
                      ),
                      const DeskPanel(
                        variant: DeskPanelVariant.summary,
                        children: [Text('Résumé')],
                      ),
                      const DeskSection(
                        title: 'À traiter',
                        variant: DeskPanelVariant.emphasis,
                        children: [],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final materials = tester
          .widgetList<Material>(
            find.descendant(
              of: find.byType(DeskWorkspace),
              matching: find.byType(Material),
            ),
          )
          .toList();
      final surface = theme.colorScheme.surface;
      expect(materials.first.color, isNot(surface));
      expect(materials[1].color, surface);
      expect(materials[2].color, isNot(surface));
      expect(materials[2].color, isNot(materials.first.color));
      expect(materials[3].shape, isNot(materials[1].shape));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(title));
      expect(opens, 1);
    });
  }
}
