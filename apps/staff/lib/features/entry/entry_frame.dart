import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import 'sign_in_form.dart' show EntryFooter;

/// The frame around everything that happens before the school opens: sign-in,
/// invitations, support, and first set-up.
class EntryFrame extends StatelessWidget {
  const EntryFrame({super.key, required this.child, this.width = 420, this.full = false});

  final Widget child;
  final double width;

  /// The page needs the room, so the brand panel gives way.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final wide = !full && MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final form = SafeArea(
      top: wide,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.xxl),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                child,
                const SizedBox(height: Gap.xxl),
                const Divider(height: 1),
                const SizedBox(height: Gap.md),
                const EntryFooter(),
              ],
            ),
          ),
        ),
      ),
    );
    final sheet = Material(
      color: c.canvas,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(Corner.sheet),
        topRight: wide ? Radius.zero : const Radius.circular(Corner.sheet),
        bottomLeft: wide ? const Radius.circular(Corner.sheet) : Radius.zero,
      ),
      child: form,
    );
    final logo = Image.asset(
      'assets/brand/edaya-horizontal-blanc.png',
      width: wide ? 168 : 136,
      semanticLabel: 'EDAYA',
      filterQuality: FilterQuality.medium,
    );
    return Scaffold(
      backgroundColor: c.frame,
      body: wide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        // The brand symbol, large and quiet, cut by the frame.
                        Positioned(
                          left: -150,
                          bottom: -170,
                          child: ExcludeSemantics(
                            child: Opacity(
                              opacity: .07,
                              child: Image.asset(
                                'assets/brand/edaya-symbole-blanc.png',
                                width: 620,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(48),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              logo,
                              const Spacer(),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Text(
                                  context.t(
                                    'Your school day, on one page.',
                                    'Votre journée d’école, sur une seule page.',
                                  ),
                                  style: context.type.displaySmall!.copyWith(color: c.onFrame),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(flex: 6, child: sheet),
              ],
            )
          : SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(padding: const EdgeInsets.all(Gap.xl), child: logo),
                  Expanded(child: sheet),
                ],
              ),
            ),
    );
  }
}
