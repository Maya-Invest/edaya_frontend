import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Bilingual copy and locale-aware formatting for everything below it.
class Lang extends InheritedWidget {
  const Lang({super.key, required this.code, required super.child});

  final String code;

  static Lang of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Lang>()!;

  String t(String en, String fr) => code == 'en' ? en : fr;

  String number(num value) => NumberFormat.decimalPattern(code).format(value);

  String date(String? iso, {bool utc = false}) => _format(iso, DateFormat.yMMMd(code), utc);

  String day(String? iso) => _format(iso, DateFormat.MMMd(code), true);

  String longDay(String? iso) => _format(iso, DateFormat.yMMMMEEEEd(code), false);

  String time(String? iso) => _format(iso, DateFormat.Hm(code), false);

  String dateTime(String? iso) => _format(iso, DateFormat.yMMMd(code).add_Hm(), false);

  String _format(String? iso, DateFormat format, bool utc) {
    final parsed = iso == null ? null : DateTime.tryParse(iso);
    if (parsed == null) return '—';
    // A bare date names a day, not an instant, so no zone may shift it.
    if (iso!.length == 10) return format.format(parsed);
    return format.format(utc ? parsed.toUtc() : parsed.toLocal());
  }

  /// Short age for recent activity, the date once it is older than a week.
  String ago(String? iso, {DateTime? now}) {
    final parsed = iso == null ? null : DateTime.tryParse(iso);
    if (parsed == null) return '—';
    final age = (now ?? DateTime.now()).difference(parsed);
    if (age.inMinutes < 1) return t('just now', 'à l’instant');
    if (age.inHours < 1) {
      return t('${age.inMinutes} min ago', 'il y a ${age.inMinutes} min');
    }
    if (age.inDays < 1) {
      return t('${age.inHours} h ago', 'il y a ${age.inHours} h');
    }
    if (age.inDays < 7) {
      return t('${age.inDays} d ago', 'il y a ${age.inDays} j');
    }
    return date(iso);
  }

  @override
  bool updateShouldNotify(Lang oldWidget) => code != oldWidget.code;
}

extension LangContext on BuildContext {
  Lang get lang => Lang.of(this);
  String t(String en, String fr) => lang.t(en, fr);
}
