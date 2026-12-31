import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';

String _path(String teacher) => '/core/teachers/${Uri.encodeComponent(teacher)}/quick-login-code';

String? _until(Workspace work, Object? millis, Lang lang) => millis is! num
    ? null
    : lang.dateTime(
        schoolTime(
          work,
          DateTime.fromMillisecondsSinceEpoch(millis.toInt(), isUtc: true).toIso8601String(),
        ),
      );

/// A short code a teacher types instead of waiting for one at each sign-in.
/// It goes straight to them and is never shown here.
class QuickLogin extends StatelessWidget {
  const QuickLogin(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) => Reads<Json>(
    key: ValueKey(person.id),
    topics: const ['quick-login'],
    load: () => context.work.client.requestRoute<Json>('GET', _path(person.id)),
    builder: (context, data) {
      final t = context.t;
      final active = data['active'] == null ? null : data.obj('active');
      final contacts = data.list('contacts');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(t('Quick sign-in code', 'Code de connexion rapide')),
          Text(
            active == null
                ? t(
                    'None in use. A code lets this teacher sign in without waiting for a message each time.',
                    'Aucun code actif. Un code permet de se connecter sans attendre un message à chaque fois.',
                  )
                : [
                    t('Sent to ${active['hint']}', 'Envoyé à ${active['hint']}'),
                    if (_until(context.work, active['expiry'], context.lang) case final end?)
                      t('valid until $end', 'valable jusqu’au $end')
                    else
                      t('no end date', 'sans date de fin'),
                  ].join(' · '),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.sm),
          if (contacts.isEmpty)
            Text(
              t(
                'Their account has no confirmed email or phone, so no code can be sent.',
                'Son compte n’a ni courriel ni téléphone confirmé : aucun code ne peut être envoyé.',
              ),
              style: context.type.bodySmall,
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => bench.act('code'),
                child: Text(
                  active == null
                      ? t('Send a code', 'Envoyer un code')
                      : t('Send a new code', 'Envoyer un nouveau code'),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class QuickLoginForm extends StatelessWidget {
  const QuickLoginForm(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) => FormRead<Json>(
    bench,
    load: () => context.work.client.requestRoute<Json>('GET', _path(person.id)),
    builder: (context, data) {
      final t = context.t;
      final work = context.work;
      final contacts = data.list('contacts');
      final ends = data.obj('expiries');
      final names = {
        'week': t('One week', 'Une semaine'),
        'month': t('30 days', '30 jours'),
        'period': t('Until the end of the term', 'Jusqu’à la fin de la période'),
        'year': t('Until the end of the school year', 'Jusqu’à la fin de l’année scolaire'),
        'none': t('No end date', 'Sans date de fin'),
      };
      return FormPanel.on(
        bench,
        title: t('Send a quick sign-in code', 'Envoyer un code de connexion rapide'),
        subtitle: Text(personName(person)),
        submit: t('Send', 'Envoyer'),
        done: t('Code sent.', 'Code envoyé.'),
        items: [
          if (data['active'] != null)
            NoteItem(
              t('The code they have now stops working.', 'Le code actuel cessera de fonctionner.'),
              tone: Tone.warn,
            ),
          ChoiceItem(
            'identifierId',
            t('Send to', 'Envoyer à'),
            initial: contacts.firstOrNull?.id,
            options: {for (final c in contacts) c.id: c.s('hint')},
          ),
          ChoiceItem(
            'expiry',
            t('It works for', 'Durée de validité'),
            initial: 'week',
            options: {
              for (final e in names.entries)
                if (ends.containsKey(e.key))
                  e.key: e.key == 'period' || e.key == 'year'
                      ? [e.value, ?_until(work, ends[e.key], context.lang)].join(' · ')
                      : e.value,
            },
          ),
        ],
        onSubmit: (values) async {
          final session = context.session;
          final answer = await work.client.requestRoute<Json>(
            'POST',
            _path(person.id),
            body: {
              // The same form sent twice asks for the same code.
              'requestId': session.idFor(
                'code-${values[PanelForm.identity]}-${values['identifierId']}-${values['expiry']}',
              ),
              'identifierId': values['identifierId'],
              'expiry': values['expiry'],
            },
          );
          session.touch(const ['quick-login']);
          switch (answer['status']) {
            case 'active':
              return;
            case 'failed':
              throw Refusal(
                t(
                  'The code could not be delivered. Choose another contact, or try later.',
                  'Le code n’a pas pu être remis. Choisissez un autre contact ou réessayez plus tard.',
                ),
              );
            default:
              throw Refusal(
                t(
                  'We cannot tell yet whether the code arrived. Ask the teacher before sending another.',
                  'Impossible de savoir si le code est arrivé. Demandez à l’enseignant avant d’en envoyer un autre.',
                ),
              );
          }
        },
      );
    },
  );
}
