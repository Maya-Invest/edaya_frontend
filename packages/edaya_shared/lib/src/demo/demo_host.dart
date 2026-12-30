import 'package:levit_flutter/levit_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import '../mobile/mobile_theme.dart';
import '../app/mobile_upgrade_gate.dart';
import '../features/settings/app_settings_controller.dart';
import '../l10n/l10n_extension.dart';
import 'demo_store.dart';
import '../features/settings/app_settings_models.dart';

import 'school_clock.dart';
import '../l10n/l10n_lookup.dart';

class DemoHost extends LScopedView<DemoModeController> {
  const DemoHost({
    super.key,
    required this.role,
    required this.initial,
    this.settings = AppSettingsSnapshot.defaults,
    required this.prepareLive,
    this.stopInspection,
    required Widget Function(DemoStore?) builder,
  }) : buildApp = builder;
  final DemoRole role;
  final DemoStore? initial;
  final AppSettingsSnapshot settings;
  final Future<void> Function() prepareLive;
  final Future<void> Function()? stopInspection;
  final Widget Function(DemoStore?) buildApp;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<DemoModeController>(
      () => DemoModeController(
        role,
        initial,
        prepareLive,
        settings,
        stopInspection: stopInspection,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, DemoModeController controller) {
    final state = controller.transition.value;
    if (state.isWaiting || state is LxError<void>) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: state.isWaiting
                ? const CircularProgressIndicator()
                : FilledButton(
                    onPressed: controller.retry,
                    child: Text(controller.retryLabel),
                  ),
          ),
        ),
      );
    }
    return DemoAccess(
      store: controller.store,
      lifecycle: controller.lifecycle,
      change: (from) => changeMode(from, controller),
      child: KeyedSubtree(
        key: ObjectKey(controller.lifecycle),
        child: controller.store == null && !kIsWeb
            ? MobileUpgradeGate(role: role, child: buildApp(null))
            : buildApp(controller.store),
      ),
    );
  }

  Future<void> changeMode(BuildContext from, DemoModeController mode) async {
    if (mode.transition.value.isWaiting) return;
    final retryLabel = from.tr.retry;
    final previous = mode.store;
    if (previous != null &&
        await showLevitDialog<bool>(
              context: from,
              builder: (context) => AlertDialog(
                title: Text(context.tr.demoExit),
                content: Text(context.tr.demoExitDetail),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(context.tr.demoExit),
                  ),
                ],
              ),
            ) !=
            true) {
      return;
    }
    if (!from.mounted || mode.isClosed || !identical(previous, mode.store)) {
      return;
    }
    await mode.switchMode(retryLabel);
  }
}

/// Outlives the mode scope. Never publish another session until cleanup
/// finishes, including work admitted by descendants.
class DemoModeController extends LevitController {
  DemoModeController(
    this.role,
    this._store,
    this.prepareLive,
    this.settings, {
    Future<void> Function()? stopInspection,
  }) : _stopInspection = stopInspection;
  Future<void> Function()? _stopInspection;

  Future<void> _detachInspection() async {
    final stop = _stopInspection;
    if (stop == null) return;
    await stop();
    _stopInspection = null;
  }

  AppSettingsSnapshot settings;
  final DemoRole role;
  final Future<void> Function() prepareLive;
  DemoStore? _store;
  DemoStore? get store => _store;
  LScopeController _lifecycle = LScopeController();
  LScopeController get lifecycle => _lifecycle;
  final _transition = LxVar<LxStatus<void>>(const LxSuccess(null));
  LxReadable<LxStatus<void>> get transition => _transition.asReadable;
  String retryLabel = '';
  bool _entering = false;
  Future<void>? _pending;

  Future<void> switchMode(String label) {
    if (_pending != null) return _pending!;
    retryLabel = label;
    _entering = _store == null;
    return retry();
  }

  Future<void> retry() =>
      _pending ??= _replace().whenComplete(() => _pending = null);

  Future<void> _replace() async {
    _transition.value = LxWaiting();
    try {
      // Unmount the Navigator first. A frame alone does not drain tasks.
      await WidgetsBinding.instance.endOfFrame;
      await lifecycle.dispose();
      if (isClosed) return;
      if (_entering) {
        _store ??= await DemoStore.start(role);
      } else {
        if (_stopInspection != null) await _detachInspection();
        await _store?.erase();
        _store = null;
        await prepareLive();
      }
      settings = await AppSettingsController.preload(
        prefix: _store?.prefix ?? '',
      );
      if (isClosed) return;
      _lifecycle = LScopeController();
      _transition.value = const LxSuccess(null);
    } catch (error, stack) {
      if (!isClosed) _transition.value = LxError(error, stack);
    }
  }

  @override
  Future<void> onBeforeClose() async {
    await super.onBeforeClose();
    await _pending;
    await lifecycle.dispose();
    if (_stopInspection != null) await _detachInspection();
    await _store?.close();
  }
}

class DemoAccess extends InheritedWidget {
  const DemoAccess({
    super.key,
    required this.store,
    required this.change,
    required this.lifecycle,
    required super.child,
  });
  final DemoStore? store;
  final LScopeController lifecycle;
  Widget buildFailure(BuildContext context, Object error) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: lifecycle.retry,
          child: Text(systemL10n().retry),
        ),
      ),
    ),
  );
  final Future<void> Function(BuildContext) change;
  static DemoAccess? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DemoAccess>();
  @override
  bool updateShouldNotify(DemoAccess oldWidget) => oldWidget.store != store;
}

class DemoButton extends StatelessWidget {
  const DemoButton({super.key});
  @override
  Widget build(BuildContext context) {
    final access = DemoAccess.of(context);
    if (access == null ||
        kIsWeb ||
        ![
          TargetPlatform.iOS,
          TargetPlatform.android,
        ].contains(defaultTargetPlatform)) {
      return const SizedBox.shrink();
    }
    return TextButton(
      onPressed: () => access.change(context),
      child: Text(
        access.store == null ? context.tr.demoTry : context.tr.demoExit,
      ),
    );
  }
}

/// Kept above the Navigator so sheets and detail routes retain the sample date.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (DemoAccess.of(context)?.store == null) return child;
    final day = DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).format(SchoolClock.demoDate);
    final colors = MobileColors.maybeOf(context);
    final frame = Column(
      children: [
        Material(
          color:
              colors?.frame ?? Theme.of(context).colorScheme.secondaryContainer,
          child: SafeArea(
            bottom: false,
            child: Center(
              child: Text(
                '${context.tr.demoLabel} · $day',
                style: colors == null
                    ? null
                    : TextStyle(color: colors.onFrameMuted),
              ),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewport = MediaQuery.of(
                context,
              ).removePadding(removeTop: true);
              return MediaQuery(
                data: viewport.copyWith(size: constraints.biggest),
                child: child,
              );
            },
          ),
        ),
      ],
    );
    return colors == null
        ? frame
        : AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: frame,
          );
  }
}

Future<bool> demoActiveInBackground() async {
  // Background FCM runs in a separate isolate with its own preference cache.
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  return prefs.containsKey(DemoStore.activeKey);
}
