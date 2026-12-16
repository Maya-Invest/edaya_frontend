import 'dart:async';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'fee.dart';
import 'fees_service.dart';

class FeesController extends ReadController<List<Fee>> with LevitTimeMixin {
  FeesController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final service = FeesService(work);
  @override
  bool get canLoad => service.canRead;
  @override
  Future<List<Fee>> read(LevitTaskContext task) => service.list();
  Uri get uri => shell.router.address;
  bool get active =>
      current &&
      canLoad &&
      const {'R078', 'R079'}.contains(shell.route.milestone?.id);
  String? get id => uri.pathSegments.elementAtOrNull(2);
  Fee? get item => data?.where((f) => f.id == id).firstOrNull;
  String get _q => uri.queryParameters['q'] ?? '';
  String _choice(String key, List<String> choices) =>
      choices.where((c) => c == uri.queryParameters[key]).firstOrNull ?? 'all';
  String get status => _choice('status', statuses);
  String get category => _choice('category', categories);
  bool get filtered =>
      category != 'all' || status != 'all' || _term.value.isNotEmpty;
  late final search = own(TextEditingController(text: _q));
  late final _term = own(LxVar(_q, isSensitive: true));
  late final scroll = own(ScrollController());
  final _limit = LxVar(50);
  int get limit => _limit.value;
  void more() => _limit.value += 50;
  bool get manage => service.canManage;
  bool get payments => work.can('PAYMENT_READ');
  bool get assignable =>
      active && item?.active == true && work.can('PAYMENT_RECORD');
  bool get assigning => uri.queryParameters['modal'] == 'assign-fee';
  bool get retrying => uri.queryParameters['modal'] == 'retry-billing';
  void startAssignment() {
    if (assignable) {
      shell.router.open(
        uri.replace(
          queryParameters: {...uri.queryParametersAll, 'modal': 'assign-fee'},
        ),
      );
    }
  }

  void assigned(String? charge, String feeId) {
    if (!active) return;
    shell.router.replace(
      Uri(
        pathSegments: ['', 'finance', 'billing', ?charge],
        queryParameters: charge == null ? {'fee': feeId} : null,
      ).toString(),
    );
  }

  void startRetry(String run) {
    if (active && service.canAutomate) {
      shell.router.open(
        uri.replace(
          queryParameters: {
            ...uri.queryParametersAll,
            'modal': 'retry-billing',
            'modalTarget': run,
          },
        ),
      );
    }
  }

  final summaryRevision = LxVar(0);
  void changed() {
    summaryRevision.value++;
  }

  FeeAction? get modal => FeeAction.values
      .where((a) => a.key == uri.queryParameters['modal'])
      .firstOrNull;
  FeeTarget? get request {
    final action = modal;
    if (!manage || action == null) return null;
    final target = uri.queryParameters['modalTarget'];
    if (action == FeeAction.create) {
      return id == null && target == null ? (action: action, fee: null) : null;
    }
    if (id != null && id != target) return null;
    final fee = data?.where((f) => f.id == target).firstOrNull;
    if (fee == null || !fee.actions.contains(action)) return null;
    return (action: action, fee: fee);
  }

  List<Fee> get matched {
    final query = _term.value.trim().toLowerCase();
    return (data ?? <Fee>[])
        .where(
          (f) =>
              (status == 'all' || status == f.status) &&
              (category == 'all' || category == f.category) &&
              f.name.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _q, isSensitive: true), (value) {
      cancelTimer('search');
      _term.value = value;
      if (search.text != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
    LxWorker.onChangeDistinct(
      lxComputed(() => (uri, request), isSensitive: true),
      (_) => _canonicalize(),
    );
  }

  void _canonicalize() {
    final fee = request?.fee;
    if (active && id == null && fee != null) {
      shell.router.replace(_address(fee.id, action: modal).toString());
    }
  }

  void type(String value) {
    _term.value = value;
    _limit.value = 50;
    debounce('search', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    _term.value = value;
    filter();
  }

  Uri _address(
    String? selected, {
    FeeAction? action,
    String? stage,
    String? kind,
  }) {
    final params = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (k, _) => const {
          'q',
          'category',
          'status',
          'modal',
          'modalTarget',
        }.contains(k),
      );
    if (_term.value.trim().isNotEmpty) params['q'] = _term.value.trim();
    if ((stage ?? status) != 'all') params['status'] = stage ?? status;
    if ((kind ?? category) != 'all') params['category'] = kind ?? category;
    if (action != null) {
      params['modal'] = action.key;
      if (selected != null) params['modalTarget'] = selected;
    }
    return Uri(
      pathSegments: ['', 'finance', 'fees', ?selected],
      queryParameters: params.isEmpty ? null : params,
    );
  }

  int get additionalFilterCount =>
      (category == 'all' ? 0 : 1) + (status == 'all' ? 0 : 1);
  void filter({String? stage, String? kind, bool reset = false}) {
    cancelTimer('search');
    if (!active || id != null || modal != null) return;
    if (reset) {
      _term.value = '';
      search.clear();
    }
    _limit.value = 50;
    shell.router.replaceQuery(
      _address(null, stage: reset ? 'all' : stage, kind: reset ? 'all' : kind),
    );
  }

  void view([Fee? fee, FeeAction? action]) {
    if (!active || action != null && !manage) return;
    cancelTimer('search');
    shell.router.open(_address(fee?.id, action: action));
  }

  void close() {
    if (active) shell.router.replace(_address(item?.id).toString());
  }

  void saved(Fee fee) {
    if (!active) return;
    shell.router.replace(_address(fee.id).toString());
    unawaited(refresh());
  }

  List<List<Object>> get csv => [
    ['name', 'category', 'status', 'amount', 'currency'],
    for (final f in matched)
      [f.name, f.category, f.status, f.price, f.currency.currency],
  ];
  void export() {
    if (active) downloadCsv('fees.csv', csv);
  }

  void billing(String? due) {
    if (active && payments && item != null) {
      shell.router.openRelated(
        Uri(
          path: '/finance/billing',
          queryParameters: {'fee': id!, 'due': ?due},
        ),
      );
    }
  }

  void placements() {
    if (active) {
      shell.router.openRelated(
        Uri(path: '/configuration/other/placement-statuses'),
      );
    }
  }
}

class FinanceSummaryController extends ReadController<Json> {
  FinanceSummaryController(this.page, this.feeId)
    : super(page.session, page.work);
  final FeesController page;
  final String? feeId;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(page.summaryRevision, (_) {
      if (current) unawaited(refresh());
    });
  }

  @override
  Future<Json> read(LevitTaskContext task) => page.service.summary(feeId);
}
