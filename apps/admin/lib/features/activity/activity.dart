import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import '../../shared/localization/labels.dart';
import '../../shared/widgets/filters.dart';

class ActivityController extends FeatureController with FilterDraft {
  ActivityController(super.workspace, super.location, this.client);
  final api.PlatformOperations client;

  @override
  Future<Json> read(LevitTaskContext task) async {
    return client.listActivity({...paging, ...filters(q, 'activity')});
  }
}

class ActivityView extends FeatureView<ActivityController>
    with FilterPanel<ActivityController> {
  api.PlatformOperations get client => controller.client;
  @override
  List<Widget> content(Json data) => [
    table(
      data,
      [
        ('Action', DeskField.identity),
        (t('Actor', 'Acteur'), DeskField.text),
        (t('Outcome', 'Résultat'), DeskField.status),
        (t('Date', 'Date'), DeskField.timestamp),
        ('Actions', DeskField.actions),
      ],
      (r) => [
        Text(r['action']),
        Text(r['actorId'] ?? '—'),
        badge(r['outcome']),
        Text(timestamp(r['createdAt'], stacked: true)),
        view(r),
      ],
      tools: filterPanel('activity'),
      expandedTools: filterFields('activity'),
      sortValues: (r) => [
        r['action'],
        r['actorId'],
        r['outcome'],
        r['createdAt'],
      ],
    ),
  ];
}
