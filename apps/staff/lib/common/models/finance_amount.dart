import 'package:intl/intl.dart';

/// Rust stores integer minor units. Keep all digits exact, including the last
/// cent near the maximum safe value for the Flutter Web target.
class FinanceAmount {
  FinanceAmount(this.currency);
  final String currency;
  static const max = 9007199254740991;
  bool get supported => RegExp(r'^[A-Z]{3}$').hasMatch(currency);
  late final int digits =
      NumberFormat.currency(locale: 'en', name: currency).decimalDigits ?? 2;
  int? parse(String text) {
    if (!supported) return null;
    final cleaned = text.trim().replaceAll(',', '.');
    if (!RegExp(
      r'^(?:[0-9]+|[0-9]{1,3}(?:[ \u00a0\u202f][0-9]{3})+)(?:\.[0-9]+)?$',
    ).hasMatch(cleaned)) {
      return null;
    }
    final parts = cleaned.replaceAll(RegExp(r'\s'), '').split('.');
    final fraction = parts.elementAtOrNull(1) ?? '';
    if (fraction.length > digits) return null;
    final value = int.tryParse(parts.first + fraction.padRight(digits, '0'));
    return value == null || value > max ? null : value;
  }

  (String, String) _split(int minor) {
    final raw = minor.abs().toString().padLeft(digits + 1, '0');
    final index = raw.length - digits;
    return (raw.substring(0, index), raw.substring(index));
  }

  String input(int minor) {
    final (major, fraction) = _split(minor);
    return digits == 0 ? major : '$major.$fraction';
  }

  String format(int minor, String language) =>
      '${formatNumber(minor, language)}\u00a0$currency';

  String formatNumber(int minor, String language) {
    final (whole, fraction) = _split(minor);
    final f = NumberFormat.decimalPattern(language);
    final value = f.format(int.parse(whole));
    final rest = digits == 0 ? '' : '${f.symbols.DECIMAL_SEP}$fraction';
    return '${minor < 0 ? "−" : ""}$value$rest';
  }
}
