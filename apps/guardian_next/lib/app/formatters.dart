import 'package:edaya_shared/edaya_shared.dart';
import 'package:intl/intl.dart';

String formatDate(DateTime date) =>
    DateFormat.yMMMd(systemL10n().localeName).format(date);
