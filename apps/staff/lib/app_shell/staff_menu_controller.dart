import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Shared by the persistent navigation and its temporary drawer in this workspace.
class StaffMenuController extends LevitController {
  StaffMenuController(this.shell, this._settings);
  final AppShellController shell;
  final SettingsController _settings;
  final scaffold = GlobalKey<ScaffoldState>();
  late final input = own(TextEditingController());
  late final focus = own(FocusNode(debugLabel: 'Menu search'));
  late final scroll = own(ScrollController(keepScrollOffset: false));
  late final _query = own(LxVar('', isSensitive: true));
  bool get hasText => _query.value.isNotEmpty;
  bool get searching => _query.value.trim().isNotEmpty;

  String get _key => 'folds-${shell.work.account.id}';
  late final _folds = own(LxVar(_readFolds()));
  Set<WorkspaceModule> _readFolds() {
    final names = preference(_key)?.split(',') ?? const [];
    return {
      for (final module in WorkspaceModule.values)
        if (names.contains(module.name)) module,
    };
  }

  bool expanded(WorkspaceModule module) =>
      module == WorkspaceModule.dashboard ||
      searching ||
      !_folds.value.contains(module);

  void toggle(WorkspaceModule module) {
    if (!shell.current || searching || module == WorkspaceModule.dashboard) {
      return;
    }
    final next = {..._folds.value};
    if (!next.remove(module)) next.add(module);
    _folds.value = next;
    remember(_key, next.map((module) => module.name).join(','));
  }

  // Start with exactly the links the shell can currently open, including
  // class-specific restrictions. Filtering never changes the saved folds.
  late final visibleLinks = lxComputed(
    () => shell.entries,
    equals: listEquals,
    eager: true,
    isSensitive: true,
  );
  Map<WorkspaceModule, List<WorkspaceLink>> groupLinks(
    List<WorkspaceLink> links, {
    bool rail = false,
  }) {
    final groups = <WorkspaceModule, List<WorkspaceLink>>{};
    final words = rail || !searching
        ? const <String>[]
        : _normalize(_query.value).split(RegExp(r'\s+'));
    final labels = StaffLabels(_settings.language);
    for (final link in links) {
      if (words.isNotEmpty) {
        final title = _normalize(
          '${link.module.label(labels)} ${link.label(labels)}',
        );
        if (!words.every(title.contains)) continue;
      }
      (groups[link.module] ??= []).add(link);
    }
    return groups;
  }

  static String _normalize(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('œ', 'oe')
      .replaceAll('’', "'");

  double _beforeSearch = 0;

  void filter(String text) {
    final wasSearching = searching;
    _query.value = text;
    if (!scroll.hasClients) return;
    if (searching) {
      if (!wasSearching) _beforeSearch = scroll.offset;
      scroll.jumpTo(0);
    } else if (wasSearching) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isClosed || searching || !scroll.hasClients) return;
        scroll.jumpTo(_beforeSearch.clamp(0, scroll.position.maxScrollExtent));
      });
    }
  }

  void clear() {
    input.clear();
    filter('');
    focus.requestFocus();
  }

  void reset() {
    focus.unfocus();
    if (!hasText) return;
    input.clear();
    filter('');
  }

  void open(WorkspaceLink link) {
    reset();
    scaffold.currentState?.closeDrawer();
    shell.navigate(link);
  }

  void submit() {
    final groups = groupLinks(visibleLinks.value);
    if (!searching || groups.length != 1) return;
    final results = groups.values.single;
    if (results.length == 1) open(results.single);
  }

  bool _focusOnOpen = false;
  void startSearch() {
    if (!shell.current || shell.profileOpen) return;
    final state = scaffold.currentState;
    if (state == null) return;
    if (state.hasDrawer && !state.isDrawerOpen) {
      _focusOnOpen = true;
      state.openDrawer();
    } else {
      _focusInput();
    }
  }

  void _focusInput() {
    focus.requestFocus();
    input.selection = TextSelection(
      baseOffset: 0,
      extentOffset: input.text.length,
    );
  }

  void drawerChanged(bool open) {
    if (open && _focusOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed && scaffold.currentState?.isDrawerOpen == true) {
          _focusInput();
        }
      });
    }
    if (!open) reset();
    _focusOnOpen = false;
  }
}
