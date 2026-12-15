import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../data/onboarding_service.dart';
import 'school_calendar.dart';

enum SchoolIssue {
  required,
  currency,
  date,
  reversed,
  outside,
  overlap,
  repeated,
  unsupported,
}

class OnboardingSchoolController extends LevitController {
  OnboardingSchoolController(
    this.settings,
    this._changed,
    this._continue,
    this.ownerIdentifier,
    SchoolInput? initial,
  ) : _draft = LxVar(
        initial ?? SchoolCalendar.defaults(DateTime.now()),
        isSensitive: true,
      );
  final SettingsController settings;
  final void Function(SchoolInput, String?) _changed;
  final VoidCallback _continue;
  final String? ownerIdentifier;
  final LxVar<SchoolInput> _draft;
  SchoolInput get draft => _draft.value;
  final _submitted = LxVar(false);
  final _fields = <String, TextEditingController>{};
  final _focus = <String, FocusNode>{};
  TextEditingController field(String key) => _fields[key]!;
  FocusNode focus(String key) => _focus[key]!;
  String _read(String key) => field(key).text;
  String _date(String key) =>
      SchoolCalendar.input(_read(key), settings.language);
  String _display(String iso) =>
      SchoolCalendar.displayDate(iso, settings.language);
  String _suggestion = '';
  late List<PeriodInput> _template;

  static const locations = {
    'France': ('FR', 'Europe/Paris'),
    'Belgique': ('BE', 'Europe/Brussels'),
    'Suisse': ('CH', 'Europe/Zurich'),
    'Canada': ('CA', 'America/Toronto'),
    'Luxembourg': ('LU', 'Europe/Luxembourg'),
    'Monaco': ('MC', 'Europe/Paris'),
    'Sénégal': ('SN', 'Africa/Dakar'),
    "Côte d'Ivoire": ('CI', 'Africa/Abidjan'),
    'Mali': ('ML', 'Africa/Abidjan'),
    'Cameroun': ('CM', 'Africa/Douala'),
    'Madagascar': ('MG', 'Indian/Antananarivo'),
    'Maroc': ('MA', 'Africa/Casablanca'),
    'Tunisie': ('TN', 'Africa/Tunis'),
    'Algérie': ('DZ', 'Africa/Algiers'),
    'Liban': ('LB', 'Asia/Beirut'),
    'Haïti': ('HT', 'America/Port-au-Prince'),
  };
  static bool available(String country, Set<String> codes) =>
      codes.contains(locations[country]?.$1 ?? country);
  Set<String> get countries => {
    ...locations.keys,
    if (draft.country.isNotEmpty) draft.country,
  };
  Set<String> get zones => {
    for (final row in locations.values) row.$2,
    'America/Montreal',
    'America/New_York',
    'America/Martinique',
    'America/Guadeloupe',
    'America/Cayenne',
    'Indian/Reunion',
    'Indian/Mayotte',
    if (draft.timeZone.isNotEmpty) draft.timeZone,
  };

  @override
  void onInit() {
    super.onInit();
    final d = draft;
    _template = SchoolCalendar.template(
      d.periodType,
      d.academicYearStart,
      d.academicYearEnd,
    );
    _suggestion = _shortName(d.name);
    final fields = {
      'name': d.name,
      'short': d.shortName ?? _suggestion,
      'city': d.city,
      'currency': d.financeCurrency ?? '',
      'start': _display(d.academicYearStart),
      'end': _display(d.academicYearEnd),
      for (var i = 0; i < 3; i++) ...{
        'label$i': '',
        'start$i': '',
        'end$i': '',
      },
    };
    for (final entry in fields.entries) {
      _fields[entry.key] = own(TextEditingController(text: entry.value));
    }
    for (final key in [...fields.keys, 'country', 'zone']) {
      _focus[key] = own(FocusNode());
    }
    for (final (i, p) in _template.indexed) {
      _fill(i, i < d.periods.length ? d.periods[i] : p);
    }
    _draft.value = _snapshot(
      type: d.periodType == 'semester' ? 'semester' : 'trimester',
    );
    LxWorker.onChangeDistinct(lxComputed(() => settings.language), (_) {
      field('start').text = _display(draft.academicYearStart);
      field('end').text = _display(draft.academicYearEnd);
      for (final (i, p) in draft.periods.indexed) {
        _fill(i, p);
      }
    });
  }

  void _fill(int i, PeriodInput p) {
    field('label$i').text = SchoolCalendar.displayLabel(
      p.label,
      settings.language,
    );
    field('start$i').text = _display(p.start);
    field('end$i').text = _display(p.end);
  }

  String _shortName(String name) => name
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .characters
      .take(32)
      .toString()
      .trim();

  SchoolInput _snapshot({
    String? country,
    String? zone,
    String? type,
    bool clean = false,
  }) {
    final mode = type ?? draft.periodType;
    String text(String key) => clean ? _read(key).trim() : _read(key);
    return SchoolInput(
      name: text('name'),
      shortName: text('short'),
      city: text('city'),
      financeCurrency: text('currency').toUpperCase(),
      country: country ?? draft.country,
      timeZone: zone ?? draft.timeZone,
      academicYearStart: _date('start'),
      academicYearEnd: _date('end'),
      periodType: mode,
      periods: List.generate(
        SchoolCalendar.count(mode),
        (i) => PeriodInput(
          label: SchoolCalendar.canonicalLabel(text('label$i')),
          start: _date('start$i'),
          end: _date('end$i'),
        ),
      ),
    );
  }

  void _publish(SchoolInput d) {
    _draft.value = d;
    _changed(d, ownerIdentifier);
  }

  void edit(String key) {
    if (key == 'name') {
      final next = _shortName(_read(key));
      if (_read('short').isEmpty || _read('short') == _suggestion) {
        field('short').text = next;
      }
      _suggestion = next;
    } else if (key == 'start' || key == 'end') {
      _recalculate();
    }
    _publish(_snapshot());
  }

  void _recalculate() {
    final start = _date('start');
    final end = _date('end');
    if (!SchoolCalendar.ordered(start, end)) return;
    final next = SchoolCalendar.template(draft.periodType, start, end);
    for (final (i, prev) in _template.indexed) {
      final a = field('start$i');
      final b = field('end$i');
      if ((_date('start$i') == prev.start && _date('end$i') == prev.end) ||
          (a.text.isEmpty && b.text.isEmpty)) {
        a.text = _display(next[i].start);
        b.text = _display(next[i].end);
      }
    }
    _template = next;
  }

  void chooseCountry(String? value, Set<String> codes) {
    if (value == null || !available(value, codes)) return;
    _publish(_snapshot(country: value, zone: locations[value]?.$2));
  }

  void chooseZone(String? value) {
    if (value != null && zones.contains(value)) {
      _publish(_snapshot(zone: value));
    }
  }

  void chooseType(String? value) {
    if (value == draft.periodType ||
        (value != 'semester' && value != 'trimester')) {
      return;
    }
    _template = SchoolCalendar.template(value!, _date('start'), _date('end'));
    for (final (i, p) in _template.indexed) {
      _fill(i, p);
    }
    _publish(_snapshot(type: value));
  }

  Future<void> chooseDate(
    String key,
    Future<DateTime?> Function(DateTime?) show,
  ) async {
    final picked = await show(SchoolCalendar.parse(_date(key)));
    if (picked == null || isClosed || isClosing) return;
    field(key).text = _display(SchoolCalendar.iso(picked));
    edit(key);
  }

  Map<String, SchoolIssue> issues(Set<String> codes) =>
      validate(draft, codes, submitted: _submitted.value);

  static Map<String, SchoolIssue> validate(
    SchoolInput d,
    Set<String> codes, {
    bool submitted = true,
  }) {
    final errors = <String, SchoolIssue>{};
    if (submitted) {
      if (d.name.trim().isEmpty) errors['name'] = SchoolIssue.required;
      if (d.city.trim().isEmpty) errors['city'] = SchoolIssue.required;
      if (!available(d.country, codes)) {
        errors['country'] = SchoolIssue.unsupported;
      }
      if (d.timeZone.trim().isEmpty) errors['zone'] = SchoolIssue.required;
      if (!RegExp(
        r'^[A-Z]{3}$',
      ).hasMatch(d.financeCurrency?.trim().toUpperCase() ?? '')) {
        errors['currency'] = SchoolIssue.currency;
      }
      if (!const {'semester', 'trimester'}.contains(d.periodType) ||
          d.periods.length != SchoolCalendar.count(d.periodType)) {
        errors['periods'] = SchoolIssue.required;
      }
    }

    bool range(String suffix, String a, String b) {
      if (SchoolCalendar.parse(a) == null) {
        if (submitted || a.length >= 10) {
          errors['start$suffix'] = SchoolIssue.date;
        }
        return false;
      }
      if (SchoolCalendar.parse(b) == null) {
        if (submitted || b.length >= 10) {
          errors['end$suffix'] = SchoolIssue.date;
        }
        return false;
      }
      if (a.compareTo(b) > 0) {
        errors['end$suffix'] = SchoolIssue.reversed;
        return false;
      }
      return true;
    }

    final start = d.academicYearStart;
    final end = d.academicYearEnd;
    final yearOk = range('', start, end);
    final seen = <String>{};
    for (final (i, p) in d.periods.indexed) {
      final title = SchoolCalendar.canonicalLabel(p.label.trim());
      if (title.isEmpty && submitted) {
        errors['label$i'] = SchoolIssue.required;
      }
      if (title.isNotEmpty && !seen.add(title)) {
        errors['label$i'] = SchoolIssue.repeated;
      }
      if (!range('$i', p.start, p.end) || !yearOk) continue;
      if (p.start.compareTo(start) < 0) errors['start$i'] = SchoolIssue.outside;
      if (p.end.compareTo(end) > 0) errors['end$i'] = SchoolIssue.outside;
      for (final prev in d.periods.take(i)) {
        if (SchoolCalendar.ordered(prev.start, prev.end) &&
            p.start.compareTo(prev.end) <= 0 &&
            prev.start.compareTo(p.end) <= 0) {
          errors['start$i'] ??= SchoolIssue.overlap;
        }
      }
    }
    return errors;
  }

  void submit(Set<String> codes) {
    _submitted.value = true;
    final invalid = issues(codes);
    if (invalid.isNotEmpty) {
      final first = focus(invalid.keys.first);
      first.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed && !isClosing && first.context != null) {
          Scrollable.ensureVisible(first.context!, alignment: 0.25);
        }
      });
      return;
    }
    _publish(_snapshot(clean: true));
    _continue();
  }
}
