// Run from the workspace root with the workspace package configuration.
// Uses the analyzer version in pubspec.lock. No app dependencies are added.
// Standalone reference tool run with --packages, using the locked workspace graph.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:convert';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:crypto/crypto.dart';

const output = 'docs/ui-inventory';
final root = Directory.current.path;
final tables = <String, List<String>>{};
final widgets = <String, List<String>>{};
final references = <String, Map<String, List<int>>>{};
final support = <String, List<String>>{};
final duplicates = <String, List<String>>{};
final names = <String, List<String>>{};
final normalized = <String, List<String>>{};
final calls = <String, Map<String, List<int>>>{};
final types = <String, Set<String>>{};
final primitives = <String, Map<String, int>>{};
final files = <String, String>{};
final headers = {
  'files': 'source sha256 types widgets builders widgetCalls imports',
  'widgets':
      'definition line base disposition constructors productionCalls consumers testCalls toolCalls',
  'builders': 'source line owner member result',
  'calls': 'definition caller lines',
  'framework':
      'constructor admin guardian staff teacher edaya_shared edaya_web_design',
  'framework-calls': 'constructor caller lines',
  'duplicates': 'match group paths',
  'resources': 'source sha256',
  'patterns': 'source line invocation',
};
void row(String table, List<Object> fields) {
  (tables[table] ??= []).add(
    fields.map((e) => e.toString().replaceAll(RegExp(r'\s+'), ' ')).join('\t'),
  );
}

String? kind(DartType? t) {
  if (t is! InterfaceType) return null;
  for (final i in [t, ...t.element.allSupertypes]) {
    final name = i.element.name;
    if (const {
      'Widget',
      'State',
      'CustomPainter',
      'Page',
      'PageTransitionsBuilder',
      'ThemeExtension',
      'DataGridSource',
      'CalendarDataSource',
    }.contains(name)) {
      return name;
    }
  }
  return null;
}

String disposition(String path, String name) {
  if (path.contains('edaya_web_design/')) return 'web library';
  if (path.contains('edaya_shared/')) {
    if (const {
      'EdayaBrandLogo',
      'EdayaStartupScreen',
      'WorkspacePageHeading',
      'WorkspaceTabs',
      'DataState',
    }.contains(name)) {
      return 'shared UI review';
    }
    return 'retain shared';
  }
  if (path.contains('/design/')) {
    if (name == 'PersonAvatar') return 'shared adapter';
    if (const {
      'SurfaceCard',
      'AttentionCard',
      'EmptyState',
      'PrototypeProgressBar',
      'SectionHeader',
      'StatusChip',
      'SummaryMetric',
    }.contains(name)) {
      return 'mobile core review';
    }
    return 'mobile variant review';
  }
  return 'retain owner';
}

class Scan extends RecursiveAstVisitor<void> {
  Scan(this.path, this.unit);
  final String path;
  final ResolvedUnitResult unit;
  bool get includeDeclarations =>
      path.contains('/lib/') || path.contains('/tool/');
  int line(AstNode n) => unit.lineInfo.getLocation(n.offset).lineNumber;
  int count = 0, builders = 0, instances = 0;
  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final e = node.declaredFragment!.element;
    final name = e.displayName;
    (types[path] ??= {}).add(name);
    final k = kind(e.thisType);
    if (includeDeclarations && k != null) {
      final id = '$path#$name';
      (names[name] ??= []).add(id);
      if (k == 'Widget') {
        count++;
        widgets[id] = [
          '${line(node)}',
          e.supertype!.element.displayName,
          path.contains('/tool/') ? 'fixture' : disposition(path, name),
          node.body.childEntities
              .whereType<ConstructorDeclaration>()
              .map(
                (c) => '${c.name?.lexeme ?? "new"}${c.parameters.toSource()}',
              )
              .join(' | '),
        ];
      } else {
        (support[path] ??= []).add('[$name](../../$path#L${line(node)})');
        row('builders', [path, line(node), name, '<class>', k]);
        builders++;
      }
    }
    super.visitClassDeclaration(node);
  }

  void builder(AstNode node, String name, DartType? t) {
    if (!includeDeclarations || t == null) return;
    final result = t.getDisplayString();
    if (kind(t) != 'Widget' &&
        !RegExp(
          r'\b(Widget|PreferredSizeWidget|WidgetBuilder|InlineSpan|TextSpan|PopupMenuEntry|DialogRoute|ThemeData|ButtonStyle|InputDecoration|TextStyle|BoxDecoration|ColorScheme|Route|Page)\b',
        ).hasMatch(result)) {
      return;
    }
    builders++;
    row('builders', [
      path,
      line(node),
      node
              .thisOrAncestorOfType<ClassDeclaration>()
              ?.declaredFragment
              ?.element
              .displayName ??
          '-',
      name,
      result,
    ]);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    builder(node, node.name.lexeme, node.declaredFragment?.element.returnType);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    builder(node, node.name.lexeme, node.declaredFragment?.element.returnType);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.name;
    if (includeDeclarations &&
        (method.startsWith('show') ||
            const {
              'styleFrom',
              'of',
              'maybeOf',
              'withValues',
              'copyWith',
              'push',
              'go',
              'pop',
              'pushNamed',
              'goNamed',
            }.contains(method))) {
      final target = node.realTarget?.toSource() ?? '';
      if (method != 'of' && method != 'maybeOf' && method != 'copyWith' ||
          const {
            'Theme',
            'MediaQuery',
            'DefaultTextStyle',
            'IconTheme',
            'ScaffoldMessenger',
            'Focus',
            'Navigator',
            'ColorScheme',
            'TextTheme',
          }.contains(target)) {
        row('patterns', [
          path,
          line(node),
          target.length > 45
              ? method
              : target.isEmpty
              ? method
              : '$target.$method',
        ]);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final e = node.constructorName.element?.enclosingElement;
    if (e != null) {
      final file = e.firstFragment.libraryFragment.source.fullName;
      final name = e.displayName;
      final local =
          file.startsWith('$root/apps/') || file.startsWith('$root/packages/');
      final widget = kind(e.thisType) == 'Widget';
      if (widget) instances++;
      if (local && widget) {
        final id = '${file.substring(root.length + 1)}#$name';
        ((calls[id] ??= {})[path] ??= []).add(line(node));
      } else if (path.contains('/lib/') &&
          !local &&
          (widget ||
              const {
                'EdgeInsets',
                'EdgeInsetsDirectional',
                'TextStyle',
                'ButtonStyle',
                'BoxDecoration',
                'BoxShadow',
                'BorderRadius',
                'Color',
                'InputDecoration',
                'BorderSide',
                'RoundedRectangleBorder',
                'TextSpan',
                'WidgetSpan',
                'ThemeData',
                'ColorScheme',
              }.contains(name))) {
        final suffix = node.constructorName.name?.name;
        final key = suffix == null ? name : '$name.$suffix';
        final app = path.split('/')[1];
        (primitives[key] ??= {}).update(app, (v) => v + 1, ifAbsent: () => 1);
        ((references[key] ??= {})[path] ??= []).add(line(node));
      }
    }
    super.visitInstanceCreationExpression(node);
  }
}

Future<void> main(List<String> args) async {
  final tracked =
      (Process.runSync('git', ['ls-files', '-z', 'apps', 'packages']).stdout
              as String)
          .split('\x00')
        ..sort();
  for (final path in tracked) {
    if (RegExp(r'\.dart$').hasMatch(path)) {
      files[path] = sha256.convert(File(path).readAsBytesSync()).toString();
    } else if (RegExp(
      r'/(web|assets|design-system|res|Assets.xcassets|l10n)/|\.storyboard$|/pubspec.yaml$',
    ).hasMatch(path)) {
      row('resources', [path, sha256.convert(File(path).readAsBytesSync())]);
    }
  }
  stdout.writeln('Resolving ${files.length} files');
  if (files.isEmpty) throw StateError('Run from the Git workspace root');
  final collection = AnalysisContextCollection(
    includedPaths: files.keys
        .map((p) => '$root/${p.split('/').take(3).join('/')}')
        .toSet()
        .toList(),
  );
  for (final path in files.keys) {
    if (path.endsWith("/main.dart")) stdout.writeln(path);
    final full = '$root/$path';
    final result = await collection
        .contextFor(full)
        .currentSession
        .getResolvedUnit(full);
    if (result is! ResolvedUnitResult) throw StateError('Cannot resolve $path');
    if (sha256.convert(utf8.encode(result.content)).toString() != files[path]) {
      throw StateError('Changed during scan $path');
    }
    final errors = result.diagnostics.where((d) => d.severity.name == 'error');
    if (errors.isNotEmpty) throw StateError('$path: ${errors.first}');
    final scan = Scan(path, result);
    result.unit.accept(scan);
    if (path.contains('/lib/')) {
      (duplicates[files[path]!] ??= []).add(path);
      final tokens = <String>[];
      for (var t = result.unit.beginToken; !t.isEof; t = t.next!) {
        tokens.add(t.lexeme);
      }
      (normalized[sha256
                  .convert(utf8.encode(jsonEncode(tokens)))
                  .toString()] ??=
              [])
          .add(path);
    }
    final directives = result.unit.directives
        .whereType<UriBasedDirective>()
        .map((d) => d.uri.stringValue)
        .join(',');
    row('files', [
      path,
      files[path]!,
      types[path]?.join(',') ?? '',
      scan.count,
      scan.builders,
      scan.instances,
      directives.isEmpty ? '-' : directives,
    ]);
  }
  await collection.dispose();
  for (final entry in files.entries) {
    if (sha256.convert(File(entry.key).readAsBytesSync()).toString() !=
        entry.value) {
      throw StateError('Changed during scan: ${entry.key}');
    }
  }
  for (final id in calls.keys) {
    if (id.contains('/lib/') && !widgets.containsKey(id)) {
      throw StateError('Missing declaration: $id');
    }
  }
  for (final entry in widgets.entries) {
    final usage = calls[entry.key] ?? {};
    int total(bool prod) => usage.entries
        .where((u) => u.key.contains('/lib/') == prod)
        .fold(0, (s, u) => s + u.value.length);
    final owners =
        usage.keys
            .where((p) => p.contains('/lib/'))
            .map((p) => p.split('/')[1])
            .toSet()
            .toList()
          ..sort();
    row('widgets', [
      entry.key,
      ...entry.value,
      total(true),
      owners.join(','),
      total(false) -
          usage.entries
              .where((e) => e.key.contains('/tool/'))
              .fold<int>(0, (n, u) => n + u.value.length),
      usage.entries
          .where((e) => e.key.contains('/tool/'))
          .fold<int>(0, (n, u) => n + u.value.length),
    ]);
    for (final u in usage.entries) {
      row('calls', [entry.key, u.key, u.value.join(',')]);
    }
  }
  for (final e in primitives.entries) {
    row('framework', [
      e.key,
      for (final app in [
        'admin',
        'guardian',
        'staff',
        'teacher',
        'edaya_shared',
        'edaya_web_design',
      ])
        e.value[app] ?? 0,
    ]);
    for (final u in references[e.key]!.entries) {
      row('framework-calls', [e.key, u.key, u.value.join(',')]);
    }
  }
  for (final group in [duplicates, names, normalized]) {
    for (final e in group.entries.where((e) => e.value.length > 1)) {
      if (group == normalized &&
          e.value.map((p) => files[p]).toSet().length == 1) {
        continue;
      }
      row('duplicates', [
        group == names
            ? 'symbol'
            : group == normalized
            ? 'tokens'
            : 'sha256',
        e.key,
        e.value.join(','),
      ]);
    }
  }
  final areas = <String, List<String>>{};
  for (final p in files.keys.where((p) => p.contains('/lib/'))) {
    final parts = p.split('/');
    final depth = parts.contains('features')
        ? parts.indexOf('features') + 2
        : parts[3] == 'src'
        ? 5
        : 4;
    final area = parts.take(depth.clamp(3, parts.length - 1)).join('/');
    (areas[area] ??= []).add(p);
  }
  final index = StringBuffer(
    '# UI by source area\n\nDirect library constructor counts appear in parentheses. The shared column lists distinct package widgets constructed by this area. See [the inventory guide](README.md) for scope and limitations.\n',
  );
  String owner = '';
  for (final area in areas.keys.toList()..sort()) {
    final current = area.split('/')[1];
    if (current != owner) {
      owner = current;
      index.writeln(
        '\n## $owner\n\n| Directory | Files | Widgets declared here | States and supporting types | Package widgets called |\n|---|---:|---|---|---|',
      );
    }
    final paths = areas[area]!.toSet();
    final defined = <String>[], used = <String>{};
    for (final key in widgets.keys) {
      final file = key.split('#').first;
      final name = key.split('#').last;
      final usage = calls[key] ?? {};
      if (paths.contains(file)) {
        final n = usage.entries
            .where((e) => e.key.contains('/lib/'))
            .fold<int>(0, (s, e) => s + e.value.length);
        defined.add('[$name](../../$file#L${widgets[key]!.first}) ($n)');
      }
      if (key.startsWith('packages/') && usage.keys.any(paths.contains)) {
        used.add(name);
      }
    }
    index.writeln(
      '| [${area.split('/').skip(3).join('/').isEmpty ? "lib" : area.split('/').skip(3).join('/')}](../../$area) | ${paths.length} | ${defined.join(", ")} | ${paths.expand((p) => support[p] ?? <String>[]).join(", ")} | ${(used.toList()..sort()).join(", ")} |',
    );
  }
  write('areas.md', index.toString(), args);
  for (final name in headers.keys) {
    final rows = tables[name]!..sort();
    final content = [
      headers[name]!.replaceAll(' ', '\t'),
      ...rows,
      '',
    ].join('\n');
    write('$name.tsv', content, args);
    stdout.writeln('$name ${rows.length}');
  }
}

void write(String name, String content, List<String> args) {
  final file = File('$output/$name');
  if (args.contains('--check')) {
    if (!file.existsSync() || file.readAsStringSync() != content) {
      stderr.writeln('Stale $name');
      exitCode = 1;
    }
  } else {
    file.writeAsStringSync(content);
  }
}
