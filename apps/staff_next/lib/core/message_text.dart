import 'package:html/dom.dart';
import 'package:html/parser.dart';

typedef SampleRun = ({String text, bool bold, bool link});

/// Parse inert content into a fixed set of text runs. Never mount provider DOM,
/// load a resource or register handlers for links in a message.
List<SampleRun> sampleRuns(String html) {
  final runs = <SampleRun>[];
  void visit(Node node, bool bold, bool link) {
    if (node is Text) {
      runs.add((text: node.data, bold: bold, link: link));
      return;
    }
    final tag = node is Element ? node.localName : null;
    if (const {
      'script',
      'style',
      'iframe',
      'svg',
      'template',
      'object',
      'head',
      'noscript',
    }.contains(tag)) {
      return;
    }
    for (final child in node.nodes) {
      visit(
        child,
        bold || const {'b', 'strong', 'h1', 'h2', 'h3'}.contains(tag),
        link || tag == 'a',
      );
    }
    if (const {'p', 'div', 'br', 'li', 'h1', 'h2', 'h3', 'tr'}.contains(tag)) {
      runs.add((text: '\n', bold: false, link: false));
    }
  }

  visit(parseFragment(html), false, false);
  while (runs.isNotEmpty && runs.last.text.trim().isEmpty) {
    runs.removeLast();
  }
  return runs;
}
