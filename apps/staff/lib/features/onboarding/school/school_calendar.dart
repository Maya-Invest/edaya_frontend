import '../../../core/school_dates.dart';
import '../data/onboarding_service.dart';

abstract final class SchoolCalendar {
  static String iso(DateTime d) => SchoolDates.iso(d);
  static DateTime? parse(String raw) => SchoolDates.parse(raw);
  static String displayDate(String value, String language) =>
      SchoolDates.displayDate(value, language);
  static String input(String raw, String language) => SchoolDates.input(raw, language);
  static int count(String type) => SchoolDates.count(type);
  static bool ordered(String a, String b) => SchoolDates.ordered(a, b);

  /// The running school year, or the coming one once the last has ended.
  static SchoolInput defaults(DateTime today) {
    final over = today.month > 7 || today.month == 7 && today.day > 3;
    final year = over ? today.year : today.year - 1;
    final start = iso(DateTime.utc(year, 9, 1));
    final end = iso(DateTime.utc(year + 1, 7, 3));
    return SchoolInput(
      name: '',
      city: '',
      country: "Côte d'Ivoire",
      timeZone: 'Africa/Abidjan',
      financeCurrency: '',
      academicYearStart: start,
      academicYearEnd: end,
      periodType: 'trimester',
      periods: template('trimester', start, end),
    );
  }

  static List<PeriodInput> template(String type, String start, String end) => [
    for (final term in SchoolDates.template(type, start, end))
      PeriodInput(label: term.label, start: term.start, end: term.end),
  ];

  static String canonicalLabel(String label) => label
      .replaceFirstMapped(
        RegExp(r'^Term\s+(\d+)$', caseSensitive: false),
        (m) => 'Trimestre ${m[1]}',
      )
      .replaceFirstMapped(
        RegExp(r'^Semester\s+(\d+)$', caseSensitive: false),
        (m) => 'Semestre ${m[1]}',
      );

  static String displayLabel(String label, String language) => language != 'en'
      ? label
      : label
            .replaceFirstMapped(
              RegExp(r'^Trimestre\s+(\d+)$', caseSensitive: false),
              (m) => 'Term ${m[1]}',
            )
            .replaceFirstMapped(
              RegExp(r'^Semestre\s+(\d+)$', caseSensitive: false),
              (m) => 'Semester ${m[1]}',
            );
}
