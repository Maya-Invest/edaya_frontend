import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import 'sections.dart';

/// The whole snapshot with only one section's values replaced. The API saves
/// one revisioned document, so a section must never carry others along.
Json mergeSettings(Json snapshot, SettingsSection section, Json values) => {
  for (final entry in snapshot.entries)
    if (entry.key != 'revision' && entry.key != 'initializedAt') entry.key: entry.value,
  for (final setting in section.settings) setting.key: values[setting.key],
};

class SettingsController extends LevitController {
  SettingsController(this.session);
  final Session session;

  late final snapshot = lxAsyncComputed<Json>(
    () async => await session.api.getSettings({}) as Json,
    emitWaitingOnRecompute: true,
  );
  late final editing = own(LxVar<SettingsSection?>(null));
  bool _outdated = false;

  void edit(SettingsSection section) => editing.value = section;
  void endEdit() {
    editing.value = null;
    if (_outdated) snapshot.refresh();
    _outdated = false;
  }

  Future<String?> save(
    Json before,
    SettingsSection section,
    Json values,
    String reason,
    String Function(String, String) t,
  ) async {
    try {
      await session.change('settings.update', {
        'revision': before['revision'],
        'settings': mergeSettings(before, section, values),
        'reason': reason,
      }, session.api.updateSettings);
      if (!isClosed) snapshot.refresh();
      return null;
    } catch (error) {
      _outdated = errorCode(error) == 'ADMIN_REVISION_CONFLICT';
      return describeError(error, t);
    }
  }
}

String settingValue(BuildContext context, Setting setting, Object? value) => switch (setting.kind) {
  SettingKind.toggle => value == false ? context.t('Off', 'Désactivé') : context.t('On', 'Activé'),
  SettingKind.days => context.t(
    '$value ${value == 1 ? 'day' : 'days'}',
    '$value ${value == 1 ? 'jour' : 'jours'}',
  ),
  SettingKind.size => _size(context, (value! as num).toInt()),
};

String _size(BuildContext context, int bytes) {
  const mb = 1024 * 1024;
  if (bytes >= mb) {
    final value = bytes / mb;
    final text = value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);
    return context.t('$text MB', '${text.replaceAll('.', ',')} Mo');
  }
  return context.t('${(bytes / 1024).round()} KB', '${(bytes / 1024).round()} Ko');
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<SettingsController>.put(
    () => SettingsController(context.session),
    builder: (context, c) {
      final status = c.snapshot();
      final data = status.lastValue;
      final section = c.editing();
      final manage = context.session.can('SETTINGS_MANAGE');
      final Widget body;
      if (status case LxError(:final error)) {
        body = FailedState(message: describeError(error, context.t), retry: c.snapshot.refresh);
      } else if (data == null) {
        body = const Padding(padding: EdgeInsets.all(Gap.xxl), child: LoadingState());
      } else {
        body = Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data['accountInvitationsEnabled'] == false)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.lg),
                    child: Notice(
                      context.t(
                        'Invitation sending is paused for the whole platform.',
                        'L’envoi des invitations est suspendu sur toute la plateforme.',
                      ),
                      tone: Tone.warn,
                    ),
                  ),
                for (final (group, title, detail) in [
                  (
                    'platform',
                    context.t('Whole platform', 'Toute la plateforme'),
                    context.t('What operators can send.', 'Ce que les opérateurs peuvent envoyer.'),
                  ),
                  (
                    'schools',
                    context.t('Every school', 'Toutes les écoles'),
                    context.t(
                      'Limits no school can exceed, and defaults a school can change.',
                      'Limites qu’aucune école ne peut dépasser et valeurs qu’une école peut modifier.',
                    ),
                  ),
                ]) ...[
                  Semantics(header: true, child: Text(title, style: context.type.titleLarge)),
                  Text(detail, style: context.type.bodySmall),
                  const SizedBox(height: Gap.md),
                  Surface(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, s)
                            in settingsSections.where((s) => s.group == group).indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          _Section(
                            section: s,
                            data: data,
                            active: identical(section, s),
                            onEdit: manage
                                ? () async {
                                    if (await context.drafts.confirmLeave(context)) c.edit(s);
                                  }
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Gap.xl),
                ],
                Notice(
                  context.t(
                    'Spark settings are blocked until Spark enforces these policies.',
                    'Les paramètres Spark sont bloqués tant que Spark n’applique pas ces règles.',
                  ),
                  tone: Tone.neutral,
                ),
              ],
            ),
          ),
        );
      }
      return Workbench(
        title: context.t('Settings', 'Paramètres'),
        scroll: true,
        body: body,
        panel: section == null || data == null || !manage
            ? null
            : _SectionEditor(c, section, data, key: ValueKey(section.id)),
      );
    },
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.section,
    required this.data,
    required this.active,
    required this.onEdit,
  });
  final SettingsSection section;
  final Json data;
  final bool active;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Container(
    color: active ? context.ed.tint : null,
    padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.copy(section.title, ''), style: context.type.titleSmall),
              const SizedBox(height: 2),
              Text(context.copy(section.description, ''), style: context.type.bodySmall),
              const SizedBox(height: Gap.sm),
              for (final setting in section.settings)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            // The value beside it already carries the unit.
                            context.copy(setting.label, '').replaceFirst(RegExp(r' \(.+\)$'), ''),
                            style: context.type.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: Gap.md),
                        if (setting.kind == SettingKind.toggle) ...[
                          Icon(
                            data[setting.key] == false
                                ? Icons.remove_circle_outline
                                : Icons.check_circle,
                            size: 16,
                            color: data[setting.key] == false ? context.ed.muted : context.ed.ok,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          settingValue(context, setting, data[setting.key]),
                          style: context.type.labelMedium,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (onEdit != null)
          Padding(
            padding: const EdgeInsets.only(left: Gap.md),
            child: TextButton(
              onPressed: onEdit,
              child: Text(
                context.t('Edit', 'Modifier'),
                semanticsLabel:
                    '${context.t('Edit', 'Modifier')} ${context.copy(section.title, '')}',
              ),
            ),
          ),
      ],
    ),
  );
}

class _SectionEditor extends StatefulWidget {
  const _SectionEditor(this.c, this.section, this.data, {super.key});
  final SettingsController c;
  final SettingsSection section;
  final Json data;

  @override
  State<_SectionEditor> createState() => _SectionEditorState();
}

class _SectionEditorState extends State<_SectionEditor> {
  // The version the person started from, whatever loads later.
  late final Json _before = widget.data;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final section = widget.section;
    String? range(String value, int low, int high) {
      final number = int.tryParse(value);
      return number == null || number < low || number > high
          ? context.t('Choose between $low and $high.', 'Choisissez entre $low et $high.')
          : null;
    }

    return Inspector(
      title: context.copy(section.title, ''),
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) c.endEdit();
      },
      scroll: false,
      child: PanelForm(
        allowUnchanged: false,
        submit: context.t('Save', 'Enregistrer'),
        items: [
          for (final setting in section.settings)
            switch (setting.kind) {
              SettingKind.toggle => ToggleItem(
                setting.key,
                context.copy(setting.label, ''),
                initial: _before[setting.key] != false,
                help: context.copy(setting.help, ''),
              ),
              SettingKind.days => TextItem(
                setting.key,
                context.copy(setting.label, ''),
                initial: '${_before[setting.key]}',
                kind: TextInputType.number,
                help: context.copy(setting.help, ''),
                check: (value) => range(value, 1, 30),
              ),
              SettingKind.size => TextItem(
                setting.key,
                '${context.copy(setting.label, '')} (${context.t('KB', 'Ko')})',
                initial: '${((_before[setting.key]! as num) / 1024).round()}',
                kind: TextInputType.number,
                help: context.copy(setting.help, ''),
                check: (value) => range(value, 256, 8192),
              ),
            },
          TextItem.reason(context.t('Reason', 'Motif')),
        ],
        onSubmit: (v) => c.save(
          _before,
          section,
          {
            for (final setting in section.settings)
              setting.key: switch (setting.kind) {
                SettingKind.toggle => v[setting.key],
                SettingKind.days => int.parse(v[setting.key]! as String),
                // An exact byte value survives when nobody touched it.
                SettingKind.size =>
                  v[setting.key] == '${((_before[setting.key]! as num) / 1024).round()}'
                      ? _before[setting.key]
                      : int.parse(v[setting.key]! as String) * 1024,
              },
          },
          v['reason']! as String,
          context.t,
        ),
        onCancel: c.endEdit,
        onDone: () {
          c.endEdit();
          showToast(
            ScaffoldMessenger.of(context),
            context.t('Settings saved', 'Paramètres enregistrés'),
          );
        },
      ),
    );
  }
}
