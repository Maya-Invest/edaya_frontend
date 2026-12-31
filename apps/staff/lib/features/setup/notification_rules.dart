import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/message_text.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'school_event.dart';

const _topics = ['notification-rules'];
const _switches = ['email', 'push', 'sms'];
const _purposes = ['business', 'invitation'];

/// What families and staff are told, and how each message leaves the app.
class NotificationRulesPage extends StatelessWidget {
  const NotificationRulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return ListBench(
      base: '/configuration/notifications',
      byPath: true,
      title: t('Notifications', 'Notifications'),
      topics: _topics,
      panelWidth: 480,
      search: t('What happened', 'Ce qui se passe'),
      load: (query) async {
        final config = await work.client.getSchoolNotificationConfiguration({});
        final settings = config.obj('settings');
        return ListPage.all(
          [
            for (final event in SchoolEvent.values)
              {'id': event.key, 'on': event.enabled(settings)},
          ],
          query,
          extra: config,
          search: (row) => [_event(row).label(t), _event(row).group.label(t)],
          where: (row) =>
              query['channel'] == null || (row['on'] as List).contains(query['channel']),
        );
      },
      labelOf: (row) => _event(row).label(t),
      emptyTitle: t('No notification', 'Aucune notification'),
      groupOf: (row) => _event(row).group.label(t),
      actions: (context, bench, page) => [
        OutlinedButton(
          onPressed: page == null ? null : () => bench.act('delivery'),
          child: Text(t('Language and phone', 'Langue et téléphone')),
        ),
        OutlinedButton(
          onPressed: page == null ? null : () => bench.act('status'),
          child: Text(t('Channel status', 'État des canaux')),
        ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Sent by', 'Envoyé par'),
          value: bench.filterOrNull('channel'),
          options: {for (final key in _switches) key: channelName(key, t)},
          onChanged: (value) => bench.setFilter({'channel': value}),
        ),
      ],
      intro: (context, bench, page) {
        final down = [
          for (final a
              in (page?.extra as Json?)?.obj('availability').list('adapters') ?? const <Json>[])
            if (a['purpose'] != 'otp' && a.on('configured') && !a.on('healthy'))
              methodName(a.s('channel'), t),
        ];
        return down.isEmpty
            ? null
            : Notice(
                t(
                  'Not working right now: ${{...down}.join(', ')}. Messages stay in the app’s inbox.',
                  'En panne actuellement : ${{...down}.join(', ')}. Les messages restent dans la boîte de réception.',
                ),
                tone: Tone.warn,
                action: TextButton(
                  onPressed: () => bench.act('status'),
                  child: Text(t('See why', 'Voir pourquoi')),
                ),
              );
      },
      columns: [
        Col(
          label: t('What happened', 'Ce qui se passe'),
          flex: 4,
          cell: (_, row) => Cell(_event(row).label(t)),
        ),
        for (final key in _switches)
          Col(
            label: channelName(key, t),
            width: 150,
            from: 640,
            cell: (context, row) =>
                _Mark(_event(row).supported.contains(key), on: (row['on'] as List).contains(key)),
          ),
      ],
      csvName: 'notification-settings',
      csv: [
        (t('Group', 'Groupe'), (r) => _event(r).group.label(t)),
        (t('What happened', 'Ce qui se passe'), (r) => _event(r).label(t)),
        (t('Key', 'Clé'), (r) => _event(r).key),
        (
          t('Possible channels', 'Canaux possibles'),
          (r) => _event(r).supported.map((c) => channelName(c, t)).join(' · '),
        ),
        for (final key in _switches)
          (
            channelName(key, t),
            (r) => (r['on'] as List).contains(key) ? t('On', 'Activé') : t('Off', 'Désactivé'),
          ),
      ],
      panel: (context, bench, id, row) {
        final config = bench.page().lastValue?.extra as Json?;
        if (config == null) return MissingRecord(bench);
        if (id == null) {
          return switch (bench.action) {
            'delivery' => _DeliveryForm(bench, config.obj('settings')),
            'status' => _Status(bench, config.obj('availability')),
            _ => null,
          };
        }
        final event = SchoolEvent.fromKey(id);
        return event == null
            ? MissingRecord(bench)
            : _EventPanel(bench, event, config.obj('settings'), key: ValueKey(id));
      },
    );
  }

  static SchoolEvent _event(Json row) => SchoolEvent.fromKey(row.id)!;
}

class _Mark extends StatelessWidget {
  const _Mark(this.possible, {required this.on});
  final bool possible, on;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (!possible) return const Cell('—');
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Icon(
        on ? Icons.check_circle : Icons.remove,
        size: 18,
        color: on ? context.ed.ok : context.ed.muted,
        semanticLabel: on ? t('On', 'Activé') : t('Off', 'Désactivé'),
      ),
    );
  }
}

class _EventPanel extends StatelessWidget {
  const _EventPanel(this.bench, this.event, this.settings, {super.key});
  final Bench bench;
  final SchoolEvent event;
  final Json settings;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final on = event.enabled(settings);
    return Inspector(
      cards: true,
      title: event.label(t),
      subtitle: Text(event.group.label(t)),
      onClose: bench.close,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('How it is sent', 'Comment elle est envoyée'),
            children: [
              if (event.invitation) ...[
                Text(
                  on.contains('sms')
                      ? t(
                          'By email, and by phone when there is no email.',
                          'Par e-mail, et par téléphone en l’absence d’e-mail.',
                        )
                      : t('By email only.', 'Par e-mail uniquement.'),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () =>
                        context.nav.open('/configuration/notifications', {'do': 'delivery'}),
                    child: Text(t('Phone settings', 'Réglages du téléphone')),
                  ),
                ),
              ] else ...[
                Text(
                  t(
                    'Always kept in the app’s inbox. Choose what else to send.',
                    'Toujours conservée dans la boîte de réception. Choisissez les autres envois.',
                  ),
                  style: context.type.bodySmall,
                ),
                const SizedBox(height: Gap.xs),
                for (final key in _switches) _Switch(event, settings, key, on: on.contains(key)),
              ],
            ],
          ),
          _Preview(event, settings.opt('defaultLocale') ?? 'fr'),
          SectionCard(
            t('What the message can contain', 'Ce que le message peut contenir'),
            children: [
              Text(
                event.variables.map((v) => templateLabel('variable.$v', t)).join(', '),
                style: context.type.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Saves as soon as it is flipped, so the example stays in view.
class _Switch extends StatefulWidget {
  const _Switch(this.event, this.settings, this.channel, {required this.on});
  final SchoolEvent event;
  final Json settings;
  final String channel;
  final bool on;

  @override
  State<_Switch> createState() => _SwitchState();
}

class _SwitchState extends State<_Switch> with LevitStateMixin {
  late final _busy = own(false.lx);

  Future<void> _flip(bool next) async {
    if (_busy.value) return;
    final session = context.session;
    final work = context.work;
    final t = context.t;
    final name = channelName(widget.channel, t);
    final on = widget.event.enabled(widget.settings);
    _busy.value = true;
    await runNow(
      context,
      () => session.run('update-school-notification-configuration', {
        'schoolId': work.schoolId,
        'expectedUpdatedAt': ?widget.settings['updatedAt'],
        'events': {
          widget.event.key: {
            for (final key in _switches)
              key == 'sms' ? 'phone' : key: key == widget.channel ? next : on.contains(key),
          },
        },
      }, touches: _topics),
      done: next ? t('$name is on.', '$name : activé.') : t('$name is off.', '$name : désactivé.'),
    );
    if (mounted) _busy.value = false;
  }

  @override
  Widget build(BuildContext context) => LWatch(
    () => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(channelName(widget.channel, context.t), style: context.type.bodyMedium),
      value: widget.on,
      onChanged: _busy() ? null : _flip,
    ),
  );
}

class _Preview extends StatefulWidget {
  const _Preview(this.event, this.locale);
  final SchoolEvent event;
  final String locale;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> with LevitStateMixin {
  late final _channel = own(LxVar(widget.event.previews.first));
  late final _locale = own(LxVar(widget.locale));

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final work = context.work;
    final channel = _channel(), locale = _locale();
    return SectionCard(
      t('Example', 'Exemple'),
      trailing: Segmented<String>(
        label: t('Language', 'Langue'),
        value: locale,
        options: const {'fr': 'FR', 'en': 'EN'},
        onChanged: (value) => _locale.value = value,
      ),
      children: [
        Wrap(
          spacing: Gap.xs,
          runSpacing: Gap.xs,
          children: [
            for (final key in widget.event.previews)
              ChoiceChip(
                label: Text(methodName(key, t)),
                selected: channel == key,
                showCheckmark: false,
                onSelected: (_) => _channel.value = key,
              ),
          ],
        ),
        const SizedBox(height: Gap.sm),
        Container(
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(
            color: context.ed.fill,
            borderRadius: BorderRadius.circular(Corner.surface),
          ),
          child: Reads<Json>(
            key: ValueKey('$channel-$locale'),
            load: () => work.client.getNotificationTemplatePreview({
              'event': widget.event.key,
              'channel': channel,
              'locale': locale,
            }),
            builder: _sample,
          ),
        ),
        const SizedBox(height: Gap.sm),
        Text(
          t('Made-up names. Nothing is sent.', 'Noms fictifs. Rien n’est envoyé.'),
          style: context.type.bodySmall,
        ),
      ],
    );
  });

  Widget _sample(BuildContext context, Json sample) {
    final t = context.t;
    final content = sample['content'] as Json?;
    if (!sample.on('available') || content == null) {
      return Text(
        [
          t('No example for this channel', 'Aucun exemple pour ce canal'),
          if (sample.opt('reason') case final why?) templateLabel('availabilityReason.$why', t),
        ].join(t(': ', ' : ')),
      );
    }
    final html = content.opt('html');
    final runs = html == null ? const <SampleRun>[] : sampleRuns(html);
    final sms = content['sms'] as Json?, whatsapp = content['whatsapp'] as Json?;
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.sm,
        children: [
          for (final title in {content.opt('subject'), content.opt('title')}.nonNulls)
            Text(title, style: context.type.titleMedium),
          if (runs.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  for (final run in runs)
                    TextSpan(
                      text: run.text,
                      style: TextStyle(
                        fontWeight: run.bold ? FontWeight.w600 : null,
                        decoration: run.link ? TextDecoration.underline : null,
                      ),
                    ),
                ],
              ),
            )
          else if (content.opt('text') case final text?)
            Text(text),
          for (final button in content.list('buttons'))
            StatusPill(button.opt('label') ?? button.s('url'), tone: Tone.primary),
          if (sms != null)
            Text(
              t(
                'Counts as ${sms.i('segments')} text message(s)',
                'Compte pour ${sms.i('segments')} SMS',
              ),
              style: context.type.bodySmall,
            ),
          if (whatsapp != null)
            Text(
              '${whatsapp.s('templateName')} · ${templateLabel('whatsappStatus.${whatsapp['status']}', t)}\n'
              '${(whatsapp['parameters'] as List? ?? const []).join(' · ')}',
              style: context.type.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.bench, this.availability);
  final Bench bench;
  final Json availability;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final adapters = availability.list('adapters');
    final templates = availability.list('whatsappVariants');
    return Inspector(
      cards: true,
      title: t('Channel status', 'État des canaux'),
      onClose: bench.endAction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (adapters.isEmpty)
            SectionCard(
              null,
              children: [Text(t('The status is not known.', 'L’état n’est pas connu.'))],
            )
          else
            for (final purpose in _purposes)
              SectionCard(
                _purpose(purpose, t),
                children: [
                  Ruled(gap: 0, [
                    for (final a in adapters)
                      if (a['purpose'] == purpose)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: TwoLine(
                                  methodName(a.s('channel'), t),
                                  [
                                    if (a.on('configured'))
                                      if (a.opt('reason') case final why?)
                                        templateLabel('availabilityReason.$why', t),
                                    if (a.i('recentRejections') > 0)
                                      t(
                                        '${a.i('recentRejections')} refused recently',
                                        '${a.i('recentRejections')} refus récents',
                                      ),
                                  ].join(' · '),
                                ),
                              ),
                              a.on('healthy')
                                  ? StatusPill(t('Working', 'Fonctionne'), tone: Tone.ok)
                                  : a.on('configured')
                                  ? StatusPill(t('Down', 'En panne'), tone: Tone.danger)
                                  : StatusPill(t('Not set up', 'Non configuré')),
                            ],
                          ),
                        ),
                  ]),
                ],
              ),
          if (templates.isNotEmpty)
            SectionCard(
              t('WhatsApp messages', 'Messages WhatsApp'),
              children: [
                Ruled(gap: 0, [
                  for (final v in templates)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: TwoLine(
                              SchoolEvent.fromKey(v.opt('key'))?.label(t) ?? v.s('key'),
                              [
                                if (v.opt('audience') case final who?)
                                  templateLabel('audience.$who', t),
                                v.s('locale').toUpperCase(),
                                v.s('name'),
                              ].join(' · '),
                            ),
                          ),
                          StatusPill(
                            templateLabel('whatsappStatus.${v['status']}', t),
                            tone: switch (v['status']) {
                              'approved' => Tone.ok,
                              'pending' || 'unknown' => Tone.warn,
                              _ => Tone.danger,
                            },
                          ),
                        ],
                      ),
                    ),
                ]),
              ],
            ),
        ],
      ),
    );
  }
}

String _purpose(String key, Translate t) => key == 'invitation'
    ? t('Account invitations', 'Invitations de compte')
    : t('School messages', 'Messages de l’école');

class _DeliveryForm extends StatelessWidget {
  const _DeliveryForm(this.bench, this.settings);
  final Bench bench;
  final Json settings;

  @override
  Widget build(BuildContext context) => FormRead<Json>(
    bench,
    load: () => context.work.client.getSchoolMessagingMethods({}),
    builder: (context, methods) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      // Without a saved policy, text messages are what the school uses today.
      ({List<String> allowed, String? usual}) held(String purpose) {
        final policy = settings.obj('phonePolicy')[purpose] as Json?;
        if (policy != null) {
          return (allowed: (policy['allowed'] as List).cast(), usual: policy.opt('default'));
        }
        final sms = purpose == 'business' || settings.on('invitationSmsEnabled');
        return (allowed: [if (sms) 'sms'], usual: sms ? 'sms' : null);
      }

      return FormPanel.on(
        bench,
        title: t('Language and phone', 'Langue et téléphone'),
        submit: t('Save', 'Enregistrer'),
        done: t('Saved.', 'Enregistré.'),
        allowUnchanged: false,
        items: [
          ChoiceItem(
            'locale',
            t('Language of the messages', 'Langue des messages'),
            initial: settings.opt('defaultLocale') ?? 'fr',
            options: const {'fr': 'Français', 'en': 'English'},
            help: t(
              'Used when a person has not chosen one.',
              'Utilisée lorsqu’une personne n’en a pas choisi.',
            ),
          ),
          for (final purpose in _purposes) ...[
            HeadItem(
              t('${_purpose(purpose, t)} by phone', '${_purpose(purpose, t)} par téléphone'),
            ),
            // Text messages already in use can be turned off here, not on.
            if (held(purpose).allowed.contains('sms'))
              ToggleItem('$purpose.sms', methodName('sms', t), initial: true),
            if ((methods[purpose] as List? ?? const []).contains('whatsapp') ||
                held(purpose).allowed.contains('whatsapp'))
              ToggleItem(
                '$purpose.whatsapp',
                'WhatsApp',
                initial: held(purpose).allowed.contains('whatsapp'),
              )
            else
              NoteItem(
                t(
                  'WhatsApp is not available for these messages.',
                  'WhatsApp n’est pas disponible pour ces messages.',
                ),
              ),
            ChoiceItem(
              '$purpose.usual',
              t('Tried first', 'Essayé en premier'),
              initial: held(purpose).usual ?? '',
              options: {
                '': t('None', 'Aucun'),
                for (final m in const ['sms', 'whatsapp']) m: methodName(m, t),
              },
              when: (values) =>
                  values['$purpose.sms'] == true && values['$purpose.whatsapp'] == true,
            ),
          ],
        ],
        onSubmit: (values) async {
          final policy = <String, Json>{};
          var moved = false;
          for (final purpose in _purposes) {
            final before = held(purpose);
            final allowed = [
              for (final m in const ['sms', 'whatsapp'])
                if (values['$purpose.$m'] == true) m,
            ];
            final chosen = values.opt('$purpose.usual');
            final usual = allowed.contains(chosen) ? chosen : allowed.firstOrNull;
            policy[purpose] = {'allowed': allowed, 'default': usual};
            moved |=
                usual != before.usual ||
                allowed.length != before.allowed.length ||
                !allowed.every(before.allowed.contains);
          }
          await session.run('update-school-notification-configuration', {
            'schoolId': work.schoolId,
            'expectedUpdatedAt': ?settings['updatedAt'],
            'defaultLocale': values['locale'],
            if (moved) 'phonePolicy': policy,
          }, touches: _topics);
        },
      );
    },
  );
}
