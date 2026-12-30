import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/app/workspace_navigation.dart';
import 'package:edaya_teacher_next/design/components/action_bar.dart';
import 'package:edaya_teacher_next/design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a sheet keeps the active field on screen after longer content wraps above it',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpWidget(
        MaterialApp(
          theme: PrototypeTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  RecordSheetPage(
                    key: const ValueKey('report'),
                    title: 'Bulletin',
                    wide: true,
                    child: SheetForm(
                      action: const SizedBox.shrink(),
                      children: [
                        // Side by side when wide, one under the other when
                        // narrow.
                        Wrap(
                          children: [
                            for (var i = 0; i < 18; i++)
                              SizedBox(
                                width: 340,
                                height: 56,
                                child: Text('Matière $i'),
                              ),
                          ],
                        ),
                        const TextField(),
                      ],
                    ),
                  ).createRoute(context),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.tap(field);
      await tester.enterText(field, 'En cours');
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(844));
      expect(
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .widget
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(find.text('En cours'), findsOneWidget);
    },
  );
}
