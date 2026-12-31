import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/edaya_tokens.g.dart';
import 'mobile_components.dart' show mobileLargeText;
import 'mobile_theme.dart';

/// The navy frame around every signed-in page. The body draws its own pale
/// sheet: [MobilePage] when it scrolls as a whole, [MobileSheet] otherwise.
class MobileFrame extends StatelessWidget {
  const MobileFrame({super.key, required this.header, required this.body});

  final Widget header, body;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: MobileColors.of(context).frame,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(bottom: false, child: MobileWidth(child: header)),
          // A page inside a navigator hides what was painted before it from
          // screen readers. The boundary keeps that away from the header.
          Expanded(
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: body,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The pale rounded sheet that holds a page on the navy frame.
class MobileSheet extends StatelessWidget {
  const MobileSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.vertical(
      top: Radius.circular(MobileCorner.sheet),
    ),
    child: Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    ),
  );
}

/// One reading width for the header, the top of a page and its content.
class MobileWidth extends StatelessWidget {
  const MobileWidth({super.key, required this.child});

  final Widget child;
  static const max = 760.0;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: max),
      child: child,
    ),
  );
}

/// A scrolling page. [top] continues the navy frame with the answer or the
/// control the page is about; [children] follow on the pale sheet.
class MobilePage extends StatelessWidget {
  const MobilePage({
    super.key,
    this.top,
    required this.children,
    this.onRefresh,
    this.storageKey,
    this.bottomRoom = 24,
  });

  final Widget? top;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Key? storageKey;

  /// Free space under the last item, for a floating button.
  final double bottomRoom;

  @override
  Widget build(BuildContext context) {
    final canvas = Theme.of(context).scaffoldBackgroundColor;
    final frame = MobileColors.of(context).frame;
    final sheet = MobileWidth(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          EdayaTokens.spaceLg,
          20,
          EdayaTokens.spaceLg,
          bottomRoom + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
    final scroll = CustomScrollView(
      key: storageKey,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (top != null)
          SliverToBoxAdapter(
            // A Material, so that ink on the frame is painted over it.
            child: Material(
              color: frame,
              child: MobileWidth(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(
                    EdayaTokens.spaceLg,
                    4,
                    EdayaTokens.spaceLg,
                    20,
                  ),
                  child: top!,
                ),
              ),
            ),
          ),
        SliverLayoutBuilder(
          builder: (context, sliver) => SliverToBoxAdapter(
            child: ConstrainedBox(
              // The sheet reaches the bottom however little it holds.
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  sliver.viewportMainAxisExtent - sliver.precedingScrollExtent,
                ),
              ),
              child: ColoredBox(
                color: frame,
                child: Material(
                  color: canvas,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(MobileCorner.sheet),
                  ),
                  child: sheet,
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final page = onRefresh == null
        ? scroll
        : RefreshIndicator(onRefresh: onRefresh!, child: scroll);
    // Overscroll shows the frame above the page and the sheet under it.
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(
              child: ColoredBox(color: frame, child: const SizedBox.expand()),
            ),
            Expanded(
              flex: 2,
              child: ColoredBox(color: canvas, child: const SizedBox.expand()),
            ),
          ],
        ),
        Material(type: MaterialType.transparency, child: page),
      ],
    );
  }
}

/// Text and controls placed on the navy frame, whatever the theme.
class MobileOnFrame extends StatelessWidget {
  const MobileOnFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final theme = Theme.of(context);
    ButtonStyle quiet(ButtonStyle? base) =>
        (base ?? const ButtonStyle()).copyWith(
          backgroundColor: WidgetStatePropertyAll(colors.frameFill),
          foregroundColor: WidgetStatePropertyAll(colors.onFrame),
          side: const WidgetStatePropertyAll(BorderSide.none),
        );
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: colors.onFrame,
          displayColor: colors.onFrame,
        ),
        iconTheme: theme.iconTheme.copyWith(color: colors.onFrame),
        // The frame answers a question; its buttons stay second to it.
        filledButtonTheme: FilledButtonThemeData(
          style: quiet(theme.filledButtonTheme.style),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: quiet(theme.outlinedButtonTheme.style),
        ),
        textButtonTheme: TextButtonThemeData(
          style: (theme.textButtonTheme.style ?? const ButtonStyle()).copyWith(
            foregroundColor: WidgetStatePropertyAll(colors.frameAccent),
          ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.onFrame),
        child: child,
      ),
    );
  }
}

/// Header of a page: back, title, context, actions.
class MobileFrameTitle extends StatelessWidget {
  const MobileFrameTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 10),
      child: IconTheme.merge(
        data: IconThemeData(color: colors.onFrame),
        child: Row(
          children: [
            if (onBack != null)
              BackButton(color: colors.onFrame, onPressed: onBack)
            else
              const SizedBox(width: EdayaTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge?.copyWith(
                        fontSize: EdayaTokens.typeFeatureTitle,
                        color: colors.onFrame,
                      ),
                    ),
                  ),
                  if (subtitle?.isNotEmpty ?? false)
                    Text(
                      subtitle!,
                      maxLines: mobileLargeText(context) ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontSize: MobileText.detail,
                        color: colors.onFrameMuted,
                      ),
                    ),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
