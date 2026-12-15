import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

enum ReadSample {
  ready,
  loading,
  refreshing,
  more,
  empty,
  noMatch,
  denied,
  unavailable,
  error,
}

class DesignSpecimensController extends LevitController {
  DesignSpecimensController(this.address, this.router, String language)
    : _language = LxVar(switch (address.queryParameters['referenceLocale']) {
        'en' => 'en',
        'fr' => 'fr',
        _ => language,
      }),
      _scale = LxVar(address.queryParameters['referenceScale'] == '2' ? 2 : 1);
  final Uri address;
  final StaffRouter? router;
  static const sections = [
    'controls',
    'confirmations',
    'collections',
    'tasks',
    'foundations',
    'read-states',
    'brand',
    'coverage',
  ];
  final _localSection = LxVar<String?>(null);
  String get section {
    final fragment =
        router?.address.fragment ?? _localSection.value ?? address.fragment;
    return sections.contains(fragment) ? fragment : sections.first;
  }

  final LxVar<String> _language;
  final LxVar<int> _scale;
  final _width = LxVar(0);
  final _dark = LxVar<bool?>(null);
  final _state = LxVar(ReadSample.ready);
  final _busy = LxVar(false);
  final _filter = LxVar('all');
  final _group = LxVar('6e A');
  final _required = LxVar('');
  final _table = LxVar(true);
  final _failure = LxVar(false);
  final _outcome = LxVar<bool?>(null);
  bool get framed => address.queryParameters['referenceFrame'] == '1';
  bool? get dark => _dark.value;
  String get language => _language.value;
  int get scale => _scale.value;
  int get width => _width.value;
  ReadSample get state => _state.value;
  bool get busy => _busy.value;
  bool get table => _table.value;
  bool get simulateFailure => _failure.value;
  bool? get deleted => _outcome.value;
  String get filter => _filter.value;
  String get group => _group.value;
  String get requiredGroup => _required.value;
  final _error = LxVar(true);
  bool get invalid => _error.value;
  late final search = own(TextEditingController());
  late final email = own(TextEditingController(text: 'famille@example.test'));
  late final name = own(TextEditingController());
  late final notes = own(
    TextEditingController(text: 'Aminata Mariam Koné-Diabaté'),
  );
  late final dates = List.generate(3, (_) => own(TextEditingController()));

  void changeSection(String next) {
    if (!sections.contains(next) || next == section) return;
    if (router == null) {
      _localSection.value = next;
    } else {
      router!.open(address.replace(fragment: next));
    }
  }

  void changeLanguage(String value) => _language.value = value;
  void changeScale(int value) => _scale.value = value;
  void changeWidth(int value) => _width.value = value;
  void changeAppearance(bool value) => _dark.value = value;
  void changeState(ReadSample value) => _state.value = value;
  void retry() => changeState(ReadSample.ready);
  void toggleBusy() => _busy.value = !busy;
  void changeView(bool next) => _table.value = next;
  void changeFilter(String next) => _filter.value = next;
  void changeGroup(String next) => _group.value = next;
  void chooseRequired(String next) => _required.value = next;
  void checkName(String value) => _error.value = value.trim().isEmpty;
  void commitSearch(String value) => search.text = value.trim();
  Future<void> date(
    int index,
    Future<DateTime?> Function(DateTime?) open,
  ) async {
    final input = DateTime.tryParse(dates[index].text);
    final selected = await open(
      input != null && input.year >= 0 && input.year <= 9999 ? input : null,
    );
    if (selected != null && !isClosed && !isClosing) {
      dates[index].text = selected.toIso8601String().substring(0, 10);
    }
  }

  void simulate(bool value) => _failure.value = value;
  void clearResult() => _outcome.value = null;
  void confirmed(bool destructive) => _outcome.value = destructive;
}

class SpecimenConfirmationController extends LevitController
    with LevitTimeMixin {
  final _waiting = LxVar(false);
  final _failed = LxVar(false);
  bool get waiting => _waiting.value;
  bool get failed => _failed.value;
  late final reason = own(TextEditingController());
  void confirm(bool simulateFailure, VoidCallback done) {
    if (waiting) return;
    _waiting.value = true;
    _failed.value = false;
    debounce('confirmation', const Duration(milliseconds: 700), () {
      _waiting.value = false;
      if (simulateFailure) {
        _failed.value = true;
      } else {
        done();
      }
    });
  }
}
