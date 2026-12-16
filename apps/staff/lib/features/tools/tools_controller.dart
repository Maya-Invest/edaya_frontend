import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/features/finance_checks/finance_checks_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'imports/import_kind.dart';

const toolsPath = '/configuration/tools';
const plannerTask = 'generate-timetable';
const importTask = 'import';
typedef ToolTask = ({String task, String step, String panel, String? batch});

class ToolsController extends LevitController {
  ToolsController(this.shell);
  final AppShellController shell;
  late final work = shell.work;
  late final router = shell.router;
  Uri get uri => router.address;
  bool get active =>
      !isClosed &&
      shell.current &&
      uri.path == toolsPath &&
      shell.route.milestone?.id == 'R069' &&
      !shell.route.denied;
  List<ImportKind> get kinds => ImportKind.allowedFor(work);
  bool get imports => kinds.isNotEmpty;
  bool get timetable => work.can('TIMETABLE_MANAGE');
  bool get checks => FinanceChecksController.allowed(work);
  ToolTask? get current => parse(uri);
  ToolTask? parse(Uri url) {
    if (url.path != toolsPath) return null;
    final params = url.queryParameters;
    final legacy = const {importTask, plannerTask}.contains(params['modal']);
    final task = params[legacy ? 'modal' : 'task'];
    final step = params[legacy ? 'modalStep' : 'taskStep'];
    final panel = params[legacy ? 'modalTab' : 'taskPanel'];
    final target = params[legacy ? 'modalTarget' : 'taskTarget'];
    if (task == importTask && imports) {
      const steps = {
        'download': 'settings',
        'upload': 'files',
        'validate': 'preview',
        'execute': 'execution',
      };
      final desired = ImportKind.parse(panel);
      final fallback = kinds.contains(ImportKind.students)
          ? ImportKind.students
          : kinds.first;
      return (
        task: importTask,
        step: importSteps.contains(step) ? step! : steps[step] ?? 'settings',
        panel: desired != null && kinds.contains(desired)
            ? desired.key
            : fallback.key,
        batch: target == null || target.isEmpty ? null : target,
      );
    }
    if (task == plannerTask && timetable) {
      return (
        task: plannerTask,
        step: ['success', 'error'].contains(step) ? step! : 'setup',
        panel: ['subjects', 'periods', 'advanced'].contains(panel)
            ? panel!
            : step == 'preferences'
            ? 'periods'
            : 'subjects',
        batch: null,
      );
    }
    return null;
  }

  Uri address(ToolTask? route) {
    final params = {...uri.queryParametersAll};
    for (final key in ['task', 'taskStep', 'taskPanel', 'taskTarget']) {
      params.remove(key);
    }
    if (const {
      importTask,
      plannerTask,
      'publish-timetable',
      'republish-timetable',
    }.contains(uri.queryParameters['modal'])) {
      for (final key in ['modal', 'modalTarget', 'modalStep', 'modalTab']) {
        params.remove(key);
      }
    }
    if (route == null && params.isEmpty) return Uri(path: toolsPath);
    return Uri(
      path: toolsPath,
      queryParameters: {
        ...params,
        if (route != null) ...{
          'task': route.task,
          'taskStep': route.step,
          'taskPanel': route.panel,
          'taskTarget': ?route.batch,
        },
      },
    );
  }

  void _canonicalize(Uri source) {
    final next = address(parse(source));
    if (source.toString() == next.toString()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (active && uri == source) router.replaceQuery(next);
    });
  }

  @override
  void onInit() {
    super.onInit();
    _canonicalize(uri);
    LxWorker.onChangeDistinct(lxComputed(() => uri, isSensitive: true), (next) {
      if (active) _canonicalize(next);
    });
  }

  void openImport({String step = 'settings', String? batch, String? kind}) {
    if (!active || !imports) return;
    final next = address((
      task: importTask,
      step: step,
      panel:
          kind ??
          current?.panel ??
          (kinds.contains(ImportKind.students) ? 'students' : kinds.first.key),
      batch: batch,
    ));
    if (current == null) {
      router.open(next);
    } else {
      router.replaceQuery(next);
    }
  }

  void plan() {
    if (active && timetable) {
      router.open(
        address((
          task: plannerTask,
          step: 'setup',
          panel: 'subjects',
          batch: null,
        )),
      );
    }
  }

  void reconcile() {
    if (active && checks) router.open(Uri(path: '$toolsPath/finance-checks'));
  }

  void close() {
    if (active) router.replaceQuery(address(null));
  }
}
