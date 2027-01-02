import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child, {double width = 1280, double text = 1}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      Lang(
        code: 'en',
        child: MaterialApp(
          theme: edayaTheme(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(size: Size(width, 900), textScaler: TextScaler.linear(text)),
            child: Scaffold(body: child),
          ),
        ),
      ),
    );
  }

  Widget panel({bool cards = true, bool? onTop}) => Inspector(
    title: 'Awa',
    cards: cards,
    actionsOnTop: onTop,
    onClose: () {},
    tabs: const Text('Tabs'),
    actions: [FilledButton(onPressed: () {}, child: const Text('Edit'))],
    child: const SectionCard('Identity', children: [Text('Body')]),
  );

  double y(WidgetTester tester, String text) => tester.getCenter(find.text(text)).dy;

  testWidgets('a message keeps its full width when a phone has no room beside it', (tester) async {
    final notice = Notice(
      'Seventeen rows look like records of the school.',
      action: OutlinedButton(onPressed: () {}, child: const Text('Update them')),
    );
    await show(tester, Align(alignment: Alignment.topLeft, child: notice));
    expect(y(tester, 'Update them'), y(tester, notice.text));
    await show(tester, Align(alignment: Alignment.topLeft, child: notice), width: 390);
    expect(y(tester, 'Update them'), greaterThan(y(tester, notice.text)));
    expect(tester.getSize(find.text(notice.text)).width, greaterThan(250));
  });

  testWidgets('closing a record brings back the rows that were on screen', (tester) async {
    Future<void> list(String? open) => show(
      tester,
      Padding(
        // The filters above the list leave while a record is open.
        padding: EdgeInsets.only(top: open == null ? 120 : 0),
        child: RecordList<int>(
          items: [for (var i = 0; i < 40; i++) i],
          idOf: (i) => '$i',
          labelOf: (i) => 'Row $i',
          onOpen: (_) {},
          selectedId: open,
          columns: [Col(label: 'Row', cell: (_, i) => Text('Row $i'))],
        ),
      ),
    );
    await list(null);
    await tester.drag(find.text('Row 5'), const Offset(0, -4000));
    await tester.pumpAndSettle();
    final before = y(tester, 'Row 39');
    await list('39');
    await tester.pumpAndSettle();
    await list(null);
    await tester.pumpAndSettle();
    expect(y(tester, 'Row 39'), before);
  });

  testWidgets('a record keeps its actions beside its name when there is room', (tester) async {
    await show(tester, panel());
    final button = tester.getRect(find.byType(FilledButton));
    final name = tester.getRect(find.text('Awa'));
    expect(button.top < name.bottom && name.top < button.bottom, isTrue, reason: 'one row');
    expect(tester.getCenter(find.text('Edit')).dx, greaterThan(640));
  });

  testWidgets('and under its name, above the tabs, when there is not', (tester) async {
    for (final (width, text) in [(400.0, 1.0), (1280.0, 2.0)]) {
      await show(tester, panel(), width: width, text: text);
      expect(y(tester, 'Edit'), greaterThan(y(tester, 'Awa')));
      expect(y(tester, 'Edit'), lessThan(y(tester, 'Tabs')));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a panel without cards keeps its actions at the foot', (tester) async {
    await show(tester, panel(cards: false));
    expect(y(tester, 'Edit'), greaterThan(y(tester, 'Body')));
    expect(y(tester, 'Edit'), greaterThan(800));

    await show(tester, panel(cards: false, onTop: true));
    expect(y(tester, 'Edit'), lessThan(y(tester, 'Body')));
  });

  testWidgets('a page of fixed width stands in the middle with its heading', (tester) async {
    await show(
      tester,
      const Workbench(
        title: 'Agenda',
        maxWidth: 800,
        body: SizedBox.expand(key: Key('body')),
      ),
    );
    final body = tester.getRect(find.byKey(const Key('body')));
    expect(body.width, 800);
    expect(body.center.dx, 640);
    expect(tester.getTopLeft(find.text('Agenda')).dx, body.left);
    // The side margins of a centered page never reach under it.
    expect(900 - body.bottom, lessThan(40));
  });

  testWidgets('a group name is a heading and opens nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, const GroupName('Sixth grade'));
    expect(
      tester.getSemantics(find.text('Sixth grade')),
      matchesSemantics(label: 'Sixth grade', isHeader: true),
    );
    semantics.dispose();
  });

  testWidgets('a slash goes into the field being typed in, and to the search otherwise', (
    tester,
  ) async {
    await show(
      tester,
      Column(
        children: [
          SearchField(value: '', hint: 'Search', onChanged: (_) {}),
          const TextField(key: ValueKey('date')),
        ],
      ),
    );
    EditableText field(Finder of) =>
        tester.widget<EditableText>(find.descendant(of: of, matching: find.byType(EditableText)));
    final date = find.byKey(const ValueKey('date')), search = find.byType(SearchField);
    await tester.tap(date);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
    await tester.pump();
    expect(field(date).focusNode.hasFocus, isTrue);
    expect(field(search).focusNode.hasFocus, isFalse);

    field(date).focusNode.unfocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
    await tester.pump();
    expect(field(search).focusNode.hasFocus, isTrue);
  });

  testWidgets('a closed tab is announced and does not open', (tester) async {
    final opened = <String>[];
    await show(
      tester,
      TabStrip(
        value: '1',
        tabs: const {'1': '1. School', '2': '2. Classes', '3': '3. Team'},
        closed: const {'3'},
        onChanged: opened.add,
      ),
    );
    await tester.tap(find.text('3. Team'));
    await tester.tap(find.text('2. Classes'));
    expect(opened, ['2']);
  });
}
