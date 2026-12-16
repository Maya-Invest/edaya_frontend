import 'dart:async';

import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/router/staff_navigation.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// The feature chooses the visible children after checking its actual grants.
/// Keep the collection element and its scroll, focus and selection in place.
class StaffLayers extends StatelessWidget {
  const StaffLayers({
    super.key,
    required this.child,
    this.panel,
    this.onClose,
    this.dialog,
    this.onCancel,
    this.wide = false,
    this.assistant = false,
    this.task = false,
    this.scroll = false,
  }) : assert(dialog == null || onCancel != null);
  final Widget child;
  final Widget? panel, dialog;
  final VoidCallback? onClose, onCancel;
  final bool wide, assistant, task, scroll;

  @override
  Widget build(BuildContext context) {
    final split = !task && MediaQuery.sizeOf(context).width >= 1024;
    final inspecting = panel != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: inspecting && !split,
          child: ExcludeSemantics(
            excluding: inspecting || dialog != null,
            child: ExcludeFocus(
              excluding: inspecting || dialog != null,
              child: IgnorePointer(
                ignoring: inspecting || dialog != null,
                child: child,
              ),
            ),
          ),
        ),
        if (panel case final detail?)
          StaffReveal(
            kind: task ? StaffPresentation.task : StaffPresentation.panel,
            onDismiss: onClose,
            split: split,
            child: detail,
          ),
        if (dialog case final editor?)
          StaffDialog(
            onDismiss: onCancel!,
            wide: wide,
            assistant: assistant,
            scroll: scroll,
            child: editor,
          ),
      ],
    );
  }
}

/// Place even a tab-local editor above the entire shell. OverlayPortal keeps
/// inherited Levit bindings and removes the editor when its owner disappears.
class StaffDialog extends StatefulWidget {
  const StaffDialog({
    super.key,
    required this.child,
    required this.onDismiss,
    this.wide = false,
    this.assistant = false,
    this.scroll = false,
    this.framed = false,
    this.panel = false,
  });
  final Widget child;
  final VoidCallback onDismiss;
  final bool wide, assistant, scroll, framed, panel;
  @override
  State<StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<StaffDialog> {
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayLocation: widget.panel
        ? OverlayChildLocation.nearestOverlay
        : OverlayChildLocation.rootOverlay,
    overlayChildBuilder: (context) {
      final close = widget.onDismiss;
      final size = MediaQuery.sizeOf(context);
      final inset = widget.assistant && size.width >= 1024 ? 32.0 : 16.0;
      final body = widget.scroll
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(Desk.inset),
              child: widget.child,
            )
          : widget.child;
      return BlockSemantics(
        child: StaffReveal(
          kind: widget.panel
              ? StaffPresentation.panel
              : StaffPresentation.dialog,
          onDismiss: close,
          split: widget.panel && size.width >= 1024,
          framed: widget.framed,
          child: widget.framed || widget.panel
              ? body
              : SafeArea(
                  minimum: EdgeInsets.fromLTRB(
                    inset,
                    inset,
                    inset,
                    inset + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: widget.assistant
                          ? 900
                          : widget.wide
                          ? 768
                          : 512,
                      height: widget.assistant ? double.infinity : null,
                      child: Material(
                        color: context.colors.surface,
                        elevation: 5,
                        borderRadius: BorderRadius.circular(Desk.dialogRadius),
                        clipBehavior: Clip.antiAlias,
                        child: MediaQuery.removeViewInsets(
                          context: context,
                          removeBottom: true,
                          child: body,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      );
    },
    child: const SizedBox.shrink(),
  );
}

/// One scrim at a time, including dialogs launched from inside a panel.
/// Keep the pointer barrier mounted below the foreground while it is dimmed.
class StaffBackdrops extends StatefulWidget {
  const StaffBackdrops({super.key, required this.child});
  final Widget child;
  @override
  State<StaffBackdrops> createState() => _StaffBackdropsState();
}

class _StaffBackdropsState extends State<StaffBackdrops> {
  final _dialogs = <Animation<double>>[];
  final active = ValueNotifier<Animation<double>?>(null);
  void _update() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) active.value = _dialogs.lastOrNull;
    });
  }

  VoidCallback show(Animation<double> value) {
    _dialogs.add(value);
    _update();
    return () {
      _dialogs.remove(value);
      _update();
    };
  }

  @override
  Widget build(BuildContext context) => widget.child;
  @override
  void dispose() {
    active.dispose();
    super.dispose();
  }
}

enum StaffPresentation { panel, dialog, task }

class StaffReveal extends StatefulWidget {
  const StaffReveal({
    super.key,
    required this.child,
    required this.kind,
    this.onDismiss,
    this.split = false,
    this.framed = false,
  });
  final StaffPresentation kind;
  final Widget child;
  final VoidCallback? onDismiss;
  final bool split, framed;
  @override
  State<StaffReveal> createState() => _StaffRevealState();
}

class _StaffRevealState extends State<StaffReveal>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this);
  late final _scope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  static const easing = Cubic(.23, 1, .32, 1);
  bool _started = false;
  VoidCallback? _detach, _release;
  _StaffBackdropsState? _backdrops;

  @override
  void didUpdateWidget(StaffReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kind != oldWidget.kind) {
      _progress.duration = Desk.motion(context, Desk.quick);
      _progress.forward(from: 0);
    } else if (_progress.isDismissed && !_progress.isAnimating) {
      // A second navigation may supersede a return before it commits.
      _progress.forward();
    }
  }

  FocusNode? _previous;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _progress.duration = Desk.motion(
      context,
      widget.kind == StaffPresentation.task ? Desk.quick : Desk.standard,
    );
    _progress.reverseDuration = Desk.motion(context, Desk.quick);
    if (!_started) {
      _started = true;
      _backdrops = context.findAncestorStateOfType<_StaffBackdropsState>();
      if (widget.kind == StaffPresentation.dialog) {
        _release = _backdrops?.show(_progress);
      }

      _previous = FocusManager.instance.primaryFocus;
      final router = context.levit.findOrNull<StaffRouter>();
      _detach = router?.onLeaveSurface((next) {
        final here = StaffNavigation(router.address);
        final there = StaffNavigation(next);
        if (widget.kind == StaffPresentation.dialog) {
          return (here.form && !there.form ||
              here.assistant && !there.assistant);
        }
        if (widget.kind == StaffPresentation.task) {
          return here.task && !there.task;
        }
        return here.inspecting &&
            !there.inspecting &&
            !there.form &&
            !there.task;
      }, _reverse);
      _progress.forward();
    } else if (_progress.duration == Duration.zero && _progress.isAnimating) {
      // The panel behind a dialog listens to the same animation. Finish a
      // live transition after layout so a resize cannot dirty a sibling
      // during build. A settled surface needs no notification at all.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _progress.duration == Duration.zero &&
            _progress.isAnimating) {
          _progress.value = _progress.status == AnimationStatus.reverse ? 0 : 1;
        }
      });
    }
  }

  Future<void> _reverse() async {
    if (!mounted || !_progress.isCompleted && !_progress.isAnimating) return;
    try {
      await _progress.reverse().orCancel;
    } on TickerCanceled {
      // A change of scope removes protected content immediately.
    }
  }

  @override
  void dispose() {
    _detach?.call();
    _release?.call();
    _scope.dispose();
    _progress.dispose();
    final previous = _previous;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (previous?.context != null &&
          previous!.canRequestFocus &&
          FocusManager.instance.primaryFocus is FocusScopeNode) {
        previous.requestFocus();
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialog = widget.kind == StaffPresentation.dialog;
    final split = widget.split;
    final width = MediaQuery.sizeOf(context).width;
    final dismiss = widget.onDismiss;
    final body = Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): ?dismiss,
          if (dialog) ...{
            const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                _ignore,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _ignore,
          },
        },
        child: FocusScope(node: _scope, autofocus: true, child: widget.child),
      ),
    );
    return AnimatedBuilder(
      animation: _progress,
      child: body,
      builder: (context, child) {
        final t = easing.transform(_progress.value);
        return AbsorbPointer(
          absorbing: _progress.status == AnimationStatus.reverse,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if ((split || dialog) && !widget.framed)
                _barrier(
                  (opacity) => ModalBarrier(
                    key: const ValueKey('staff-scrim'),
                    color: context.colors.scrim.withValues(
                      alpha: (dialog ? .36 : .32) * t * opacity,
                    ),
                    onDismiss: dismiss,
                    dismissible: dismiss != null,
                    barrierSemanticsDismissible: false,
                  ),
                ),
              if (dialog)
                Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: widget.framed ? 1 : .97 + .03 * t,
                    child: child,
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: split ? width / 2 : double.infinity,
                    height: double.infinity,
                    child: FractionalTranslation(
                      translation: Offset((1 - t) * (split ? 1 : .06), 0),
                      child: Opacity(
                        opacity: split ? 1 : t,
                        child: Material(
                          color: context.colors.surface,
                          elevation: split ? 5 : 0,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _barrier(Widget Function(double) build) {
    final backdrop = _backdrops;
    if (backdrop == null) return build(1);
    return ValueListenableBuilder<Animation<double>?>(
      valueListenable: backdrop.active,
      builder: (_, cover, _) {
        if (cover == null || cover == _progress) return build(1);
        return AnimatedBuilder(
          animation: cover,
          builder: (_, _) => build(1 - easing.transform(cover.value)),
        );
      },
    );
  }

  static void _ignore() {}
}

/// A fixed header and one scroller. Retain the feature's title, buttons and
/// PageStorage identity. Long headings wrap before their actions clip.
class StaffScrollPage extends StatelessWidget {
  const StaffScrollPage({
    super.key,
    required this.child,
    this.controller,
    this.footer,
  });
  final DeskPage child;
  final ScrollController? controller;
  final Widget? footer;

  Widget _heading(BuildContext context) {
    final surface = context.findAncestorWidgetOfExactType<StaffReveal>();
    final close =
        surface?.kind == StaffPresentation.dialog &&
            child.primary == null &&
            child.refresh == null
        ? surface?.onDismiss
        : null;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: Desk.gutter(MediaQuery.sizeOf(context).width),
        vertical: Desk.related,
      ),
      child: OverflowBar(
        spacing: Desk.related,
        overflowSpacing: Desk.micro,
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.end,
        children: [
          if (child.title case final title?)
            Semantics(
              header: true,
              child: Text(title, style: context.type.headlineLarge),
            ),
          if (child.primary != null || child.refresh != null || close != null)
            DeskGroup([
              ?child.primary,
              ?child.refresh,
              if (close != null) CloseButton(onPressed: close),
            ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!box.hasBoundedHeight) {
        return SingleChildScrollView(
          controller: controller,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [child, ?footer],
          ),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (child.title != null ||
              child.primary != null ||
              child.refresh != null) ...[
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .42),
              child: SingleChildScrollView(
                primary: false,
                child: _heading(context),
              ),
            ),
            const Divider(height: 1),
          ],
          Flexible(
            child: SingleChildScrollView(
              controller: controller,
              child: DeskPage(body: child.body, reading: child.reading),
            ),
          ),
          if (footer != null) ...[
            const Divider(height: 1),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .28),
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.all(Desk.inset),
                child: footer!,
              ),
            ),
          ],
        ],
      );
    },
  );
}
