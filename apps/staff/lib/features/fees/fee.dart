import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/finance_amount.dart';

const categories = [
  'tuition',
  'transport',
  'meals',
  'materials',
  'activities',
  'other',
];
const statuses = ['active', 'draft', 'archived'];
const billingModes = ['off', 'all', 'matching'];

enum FeeAction {
  create('create'),
  edit('edit'),
  archive('archive'),
  activate('activate');

  const FeeAction(this.key);
  final String key;
}

typedef FeeTarget = ({FeeAction action, Fee? fee});

class Fee {
  Fee(Json row)
    : id = row['id'],
      name = row['name'],
      shortName = row['shortName'],
      description = row['description'] ?? '',
      category = row['category'],
      status = row['status'],
      price = row['defaultPrice'],
      currency = FinanceAmount(row['currency']),
      automatic = row['autoBilling'],
      terms = row['billingTerms'] {
    if (id.isEmpty ||
        !categories.contains(category) ||
        !statuses.contains(status) ||
        price <= 0 ||
        price > FinanceAmount.max ||
        !currency.supported ||
        !billingModes.contains(mode) ||
        terms['kind'] != 'one_time') {
      throw const FormatException('Invalid fee');
    }
  }
  final String id, name, shortName, description, category, status;
  final int price;
  final FinanceAmount currency;
  final Json automatic, terms;
  String get mode => automatic['mode'];
  bool get active => status == 'active';
  bool get archived => status == 'archived';
  String get dueDate => day(terms['singleDueDate']);
  static String day(String? date) => date?.split('T').first ?? '';
  List<Json> get installments => rows(terms['installments'] ?? []);
  List<FeeAction> get actions => [
    if (!archived) FeeAction.edit,
    active ? FeeAction.archive : FeeAction.activate,
  ];
}

class BillingOptions {
  BillingOptions(Json input)
    : allowed = input['canConfigureAutomatic'] == true,
      grades = _labels(input['gradeLevels']),
      placements = _labels(input['placementStatuses']);
  static Map<String, String> _labels(dynamic list) => {
    for (final row in rows(list)) row['id'] as String: row['label'] as String,
  };
  final bool allowed;
  final Map<String, String> grades, placements;
}
