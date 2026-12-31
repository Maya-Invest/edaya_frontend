import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/scope.dart';
import '../features/shared/peeks.dart';

/// A linked record, opened over the page without leaving it.
///
/// Whatever is under it stays as it is, including a half-typed form, so a
/// registrar can look up a guardian in the middle of a transfer.
class PeekLayer extends StatelessWidget {
  const PeekLayer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(
    BuildContext context,
  ) => LWatch.select(() => context.nav.location.queryParameters['peek'], (peek) {
    final at = peek?.indexOf(':') ?? -1;
    final open = at > 0;
    return CallbackShortcuts(
      bindings: {if (open) const SingleActivator(LogicalKeyboardKey.escape): context.nav.endPeek},
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: open,
              child: ExcludeSemantics(excluding: open, child: child),
            ),
            if (open) ...[
              Positioned.fill(
                child: GestureDetector(
                  onTap: context.nav.endPeek,
                  child: const ColoredBox(color: Color(0x4D0F172A)),
                ),
              ),
              Positioned(
                top: box.maxWidth < 560 ? 0 : 10,
                bottom: box.maxWidth < 560 ? 0 : 10,
                right: box.maxWidth < 560 ? 0 : 10,
                width: box.maxWidth < 560 ? box.maxWidth : 440,
                child: Material(
                  elevation: 12,
                  color: context.ed.surface,
                  borderRadius: BorderRadius.circular(box.maxWidth < 560 ? 0 : Corner.surface + 4),
                  clipBehavior: Clip.antiAlias,
                  child: FocusScope(
                    autofocus: true,
                    child: PeekCard(
                      key: ValueKey(peek),
                      kind: peek!.substring(0, at),
                      id: peek.substring(at + 1),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  });
}
