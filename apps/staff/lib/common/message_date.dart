import 'package:edaya_staff/common/copy.dart';
import 'package:intl/intl.dart';

extension MessageDate on StaffLabels {
  String timestamp(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return t('Non renseigné', 'Not provided');
    final offset = d.timeZoneOffset;
    final minutes = offset.inMinutes.abs() % 60;
    final zone =
        'UTC${offset.isNegative ? "−" : "+"}${offset.inHours.abs()}${minutes == 0 ? "" : ":${minutes.toString().padLeft(2, "0")}"}';
    return '${DateFormat.yMMMd(language).add_Hm().format(d)} $zone';
  }
}
