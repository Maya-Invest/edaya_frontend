import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../core/session.dart';

/// Reads school data under an owner's consent. Every read is audited, so data
/// loads only when asked for and is dropped with the panel or the permission.
class ConsentedReads extends StatefulWidget {
  // A replacement approval must never inherit this grant's result or pending work.
  ConsentedReads(this.grant) : super(key: ValueKey((grant.id, grant.revision)));
  final Grant grant;

  @override
  State<ConsentedReads> createState() => _ConsentedReadsState();
}

class _ConsentedReadsState extends State<ConsentedReads> with LevitStateMixin {
  late final _data = own(LxVar<Json?>(null, isSensitive: true));
  late final _busy = own(LxVar<String?>(null));
  late final _error = own(''.lx);

  bool get _allowed =>
      widget.grant.readable &&
      context.session.operator?.id == widget.grant.operatorId &&
      context.session.can('SUPPORT_ACCESS');

  Future<void> _read(String action) async {
    if (_busy.value != null || !_allowed) return;
    final session = context.session;
    final t = context.t;
    Levit.batch(() {
      _busy.value = action;
      _data.value = null;
      _error.value = '';
    });
    try {
      final Json result = await session.change('support.read', {
        'grantId': widget.grant.id,
        'action': action,
      }, session.api.readSupport);
      if (mounted && _allowed) _data.value = result;
    } catch (error) {
      if (mounted) _error.value = describeError(error, t);
    } finally {
      if (mounted) _busy.value = null;
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final data = _data();
    final busy = _busy();
    if (!_allowed) return const SizedBox.shrink();
    final summary = data?['summary'] as Json?;
    final structure = data?['structure'] as Json?;
    final onboarding = data?['onboarding'] as Json?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final action in widget.grant.actions)
              OutlinedButton(
                onPressed: busy != null ? null : () => _read(action),
                child: busy == action ? const Loader(size: 18) : Text(context.word(action)),
              ),
          ],
        ),
        if (_error() case final message when message.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          Notice(message, tone: Tone.danger, live: true),
        ],
        if (data != null) ...[
          const SizedBox(height: Gap.md),
          Container(
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(
              color: context.ed.wash,
              borderRadius: BorderRadius.circular(Corner.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.word(data['action'] as String), style: context.type.titleSmall),
                Facts([
                  if (summary != null) ...[
                    (context.t('School', 'École'), summary['name']),
                    (
                      context.t('Location', 'Lieu'),
                      [summary['city'], summary['country']].nonNulls.join(', '),
                    ),
                  ],
                  if (structure != null) ...[
                    (context.t('Academic years', 'Années scolaires'), structure['academicYears']),
                    (context.t('Grade levels', 'Niveaux'), structure['gradeLevels']),
                    (context.t('Classes', 'Classes'), structure['classGroups']),
                  ],
                  if (onboarding != null) ...[
                    (
                      context.t('Setup complete', 'Configuration terminée'),
                      onboarding['completed'] == true
                          ? context.t('Yes', 'Oui')
                          : context.t('No', 'Non'),
                    ),
                    (context.t('Step', 'Étape'), onboarding['step']),
                  ],
                ]),
                Text(
                  context.t(
                    'This read was authorized by the owner and recorded. Read again for current data.',
                    'Lecture autorisée par le propriétaire et consignée. Relancez-la pour des données à jour.',
                  ),
                  style: context.type.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  });
}
