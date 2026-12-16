import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_quick_login_controller.dart';

class TeacherQuickLogin extends LScopedView<TeacherQuickLoginController> {
  const TeacherQuickLogin({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherQuickLoginController>(
        () =>
            TeacherQuickLoginController(scope.find<TeacherProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherQuickLoginController controller,
  ) {
    final c = controller, t = context.t;
    if (c.missing) return const SizedBox.shrink();
    String expiration(num? stamp) {
      if (stamp == null) return t('Sans expiration', 'No expiry');
      final when = DateTime.fromMillisecondsSinceEpoch(stamp.toInt());
      final local = MaterialLocalizations.of(context);
      return '${local.formatMediumDate(when)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(when))}';
    }

    final labels = {
      'week': t('Semaine', 'Week'),
      'month': t('Mois', 'Month'),
      'period': t('Période', 'Period'),
      'year': t('Année scolaire', 'School year'),
      'none': expiration(null),
    };
    return result(
      context,
      c,
      (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          const Divider(),
          Text(
            t('Connexion rapide', 'Quick login'),
            style: context.type.titleMedium,
          ),
          if (c.active case final current?)
            Text(
              '${current['channel']} · ${current['hint']} · ${expiration(current['expiry'])}',
            ),
          if (c.contacts.isEmpty)
            Text(t('Aucun contact vérifié.', 'No verified contact.'))
          else if (c.open) ...[
            DropdownButtonFormField<String>(
              initialValue: c.identifier,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Destinataire', 'Recipient'),
              ),
              items: [
                for (final entry in c.contacts)
                  DropdownMenuItem<String>(
                    value: entry['id'],
                    child: Text('${entry['channel']} · ${entry['hint']}'),
                  ),
              ],
              onChanged: c.busy ? null : c.choose,
            ),
            DropdownButtonFormField<String>(
              initialValue: c.expiry,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Validité', 'Validity')),
              items: [
                for (final entry in labels.entries)
                  DropdownMenuItem<String>(
                    value: entry.key,
                    enabled: c.expiries.containsKey(entry.key),
                    child: Text(entry.value),
                  ),
              ],
              onChanged: c.busy ? null : c.period,
            ),
            if (c.expiries[c.expiry] != null)
              Text(expiration(c.expiries[c.expiry])),
            DeskGroup([
              TextButton(
                onPressed: c.busy ? null : c.toggle,
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                onPressed: c.canIssue ? c.issue : null,
                child: Text(t('Envoyer le code', 'Send code')),
              ),
            ]),
          ] else
            DeskGroup([
              OutlinedButton(
                onPressed: c.busy ? null : c.toggle,
                child: Text(
                  c.active == null
                      ? t('Créer un code', 'Create code')
                      : t('Renouveler le code', 'Renew code'),
                ),
              ),
              if (c.canReveal)
                TextButton(
                  onPressed: c.busy ? null : c.reveal,
                  child: Text(t('Afficher le code de test', 'Show test code')),
                ),
              if (c.canReveal && c.code.isNotEmpty) Text(c.code),
            ]),
          if (c.busy) const LinearProgressIndicator(),
          if (c.notice.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Text(switch (c.notice) {
                'active' => t('Code envoyé.', 'Code sent.'),
                'failed' => t('Échec de l’envoi.', 'Delivery failed.'),
                'unavailable' => t(
                  'Service indisponible. Réessayez.',
                  'Service unavailable. Try again.',
                ),
                _ => t('Envoi non confirmé.', 'Delivery unconfirmed.'),
              }),
            ),
        ],
      ),
    );
  }
}
