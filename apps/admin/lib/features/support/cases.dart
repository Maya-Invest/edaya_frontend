import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';
import 'expiry.dart';
import 'reader.dart';

const caseStatuses = ['open', 'in-progress', 'waiting-for-school', 'resolved', 'closed'];
const casePriorities = ['normal', 'high', 'urgent'];
const consentActions = ['school.summary', 'school.structure', 'school.onboarding'];

class CasesController extends ListingController<SupportCase> {
  CasesController(super.session, super.nav) : super(path: '/support');

  @override
  String idOf(SupportCase item) => item.id;

  /// Unresolved work is the default. The Svelte page showed everything first.
  bool get all => filter('view') == 'all';

  late final grants = lxAsyncComputed<List<Grant>>(
    () async {
      final id = selectedId;
      if (id == null) return const [];
      final result = await session.api.listSupportGrants({'limit': 100, 'offset': 0});
      return [
        for (final row in result.items)
          if (Grant(row).caseId == id) Grant(row),
      ];
    },
    emitWaitingOnRecompute: true,
    isSensitive: true,
  );

  @override
  Future<ListPage<SupportCase>> load(Map<String, String> query, int offset) async {
    final result = await session.api.listSupportCases({
      'offset': offset,
      'limit': pageSize + 1,
      'unresolved': query['view'] != 'all',
      if (query['q'] case final q? when q.isNotEmpty) 'search': q,
    });
    return probe([for (final row in result.items) SupportCase(row)], offset);
  }

  Future<void> start(String schoolId, String subject, String description) => session.change(
    'case.create',
    {'schoolId': schoolId, 'subject': subject, 'description': description},
    session.api.createSupportCase,
  );

  static const _same = Object();

  Future<void> update(
    SupportCase row, {
    String? status,
    String? priority,
    Object? assignee = _same,
  }) async {
    await session.change('case.update', {
      'id': row.id,
      'revision': row.revision,
      'assigneeId': identical(assignee, _same) ? row.assigneeId : assignee,
      'priority': priority ?? row.priority,
      'status': status ?? row.status,
    }, session.api.updateSupportCase);
    // Settling a case ends its temporary access on the server.
    if (status != null && !isClosed) grants.refresh();
  }

  Future<void> reply(SupportCase row, String text, {required bool internal}) => session.change(
    'case.reply',
    {'id': row.id, 'revision': row.revision, 'text': text, 'internal': internal},
    session.api.replySupportCase,
  );

  Future<void> requestAccess(SupportCase row, List<String> actions, int minutes) async {
    await session.change('support.request', {
      'caseId': row.id,
      'actions': actions,
      'minutes': minutes,
    }, session.api.requestSupportGrant);
    if (!isClosed) grants.refresh();
  }
}

class CasesPage extends StatelessWidget {
  const CasesPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<CasesController>.put(
    () => CasesController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => ListingBench<SupportCase>(
      controller: c,
      panelWidth: 520,
      title: context.t('Support cases', 'Dossiers d’assistance'),
      actions: (context, _) => [
        if (context.session.can('SUPPORT_MANAGE'))
          FilledButton.icon(
            onPressed: c.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(context.t('Open a case', 'Ouvrir un dossier')),
          ),
      ],
      filters: (context) => [
        Segmented<bool>(
          label: context.t('Which cases', 'Quels dossiers'),
          value: c.all,
          options: {false: context.t('To resolve', 'À résoudre'), true: context.t('All', 'Tous')},
          onChanged: (all) => c.setFilter({'view': all ? 'all' : null, 'unresolved': null}),
        ),
        SearchField(
          hint: context.t('Search cases', 'Rechercher un dossier'),
          value: c.filter('q'),
          onChanged: (value) => c.setFilter({'q': value}),
        ),
      ],
      emptyTitle: c.all
          ? context.t('No cases yet', 'Aucun dossier pour le moment')
          : context.t('Every case is resolved', 'Tous les dossiers sont résolus'),
      emptyDetail: c.all
          ? null
          : context.t(
              'Choose “All” to see past cases.',
              'Choisissez « Tous » pour voir les anciens dossiers.',
            ),
      emptyIcon: Icons.forum_outlined,
      leading: (_, row) => SchoolCrest(row.schoolId),
      labelOf: (row) =>
          '${row.subject}, ${context.directory.schoolName(row.schoolId) ?? row.schoolId}, '
          '${context.word(row.status)}, ${context.word(row.priority)}',
      columns: [
        Col(
          label: context.t('Case', 'Dossier'),
          flex: 6,
          cell: (context, row) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (row.priority != 'normal') ...[
                    Icon(
                      row.priority == 'urgent'
                          ? Icons.keyboard_double_arrow_up
                          : Icons.keyboard_arrow_up,
                      size: 17,
                      color: row.priority == 'urgent' ? context.ed.danger : context.ed.warn,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Flexible(
                    child: Text(
                      row.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleSmall,
                    ),
                  ),
                ],
              ),
              SchoolName(row.schoolId, style: context.type.bodySmall),
            ],
          ),
        ),
        Col(
          label: context.t('Assigned to', 'Responsable'),
          flex: 3,
          from: 720,
          cell: (context, row) => row.assigneeId == null
              ? Text(
                  context.t('Nobody yet', 'Personne'),
                  style: context.type.bodyMedium!.copyWith(color: context.ed.muted),
                )
              : OperatorName(row.assigneeId),
        ),
        Col(
          label: context.t('Updated', 'Mis à jour'),
          width: 116,
          from: 640,
          cell: (context, row) => Cell(context.lang.ago(row.updatedAt)),
        ),
        Col(
          label: context.t('Status', 'État'),
          width: 168,
          cell: (context, row) => context.status(row.status),
        ),
      ],
      panel: (context, row, action) {
        if (action == 'create') return _CaseForm(c);
        if (row == null) return null;
        if (action == 'request') return _RequestForm(c, row);
        return _CasePanel(c, row, key: ValueKey(row.id));
      },
    ),
  );
}

class _CaseForm extends StatelessWidget {
  const _CaseForm(this.c);
  final CasesController c;

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Open a case', 'Ouvrir un dossier'),
    onClose: () async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    },
    scroll: false,
    child: PanelForm(
      submit: context.t('Open the case', 'Ouvrir le dossier'),
      items: [
        CustomItem(
          'school',
          context.t('School', 'École'),
          initial: c.presetSchool,
          builder: (_, value, onChanged, _) =>
              SchoolField(value: value! as String, onChanged: onChanged),
          check: (value) => (value! as String).isEmpty
              ? context.t('Choose the school this is about.', 'Choisissez l’école concernée.')
              : null,
        ),
        TextItem('subject', context.t('Subject', 'Objet'), min: 3, max: 200),
        TextItem(
          'description',
          context.t('What happened', 'Ce qui s’est passé'),
          min: 3,
          max: 5000,
          lines: 5,
        ),
      ],
      onSubmit: (v) => c.attempt(
        context.t,
        () => c.start(v['school']! as String, v['subject']! as String, v['description']! as String),
      ),
      onCancel: c.endAction,
      onDone: () {
        c.endAction();
        context.attention.refresh();
        showToast(ScaffoldMessenger.of(context), context.t('Case opened', 'Dossier ouvert'));
      },
    ),
  );
}

class _RequestForm extends StatelessWidget {
  const _RequestForm(this.c, this.row);
  final CasesController c;
  final SupportCase row;

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Request access', 'Demander un accès'),
    subtitle: SchoolName(row.schoolId, style: context.type.bodySmall),
    onClose: () async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    },
    scroll: false,
    child: PanelForm(
      submit: context.t('Ask the owner', 'Demander au propriétaire'),
      items: [
        NoteItem(
          context.t(
            'The school owner must agree. The time runs from now, even if they answer late.',
            'Le propriétaire de l’école doit donner son accord. Le délai court dès maintenant, même s’il répond tard.',
          ),
        ),
        ChoiceItem(
          'minutes',
          context.t('For how long', 'Durée'),
          initial: 30,
          options: {
            15: context.t('15 min', '15 min'),
            30: context.t('30 min', '30 min'),
            60: context.t('1 hour', '1 heure'),
            0: context.t('Another duration', 'Autre durée'),
          },
        ),
        TextItem(
          'custom',
          context.t('Minutes (1 to 60)', 'Minutes (de 1 à 60)'),
          kind: TextInputType.number,
          when: (values) => values['minutes'] == 0,
          check: (value) {
            final minutes = int.tryParse(value) ?? 0;
            return minutes < 1 || minutes > 60
                ? context.t('Choose between 1 and 60 minutes.', 'Choisissez entre 1 et 60 minutes.')
                : null;
          },
        ),
        CustomItem(
          'actions',
          context.t('What you need to read', 'Ce que vous devez lire'),
          initial: consentActions.toSet(),
          builder: (context, value, onChanged, _) => Checklist(
            options: {for (final action in consentActions) action: context.word(action)},
            value: value! as Set<String>,
            onChanged: onChanged,
          ),
          check: (value) => (value! as Set).isEmpty
              ? context.t('Choose at least one.', 'Choisissez au moins un élément.')
              : null,
        ),
      ],
      onSubmit: (v) => c.attempt(
        context.t,
        () => c.requestAccess(
          row,
          (v['actions']! as Set).cast<String>().toList(),
          v['minutes'] == 0 ? int.parse(v['custom']! as String) : v['minutes']! as int,
        ),
      ),
      onCancel: c.endAction,
      onDone: () {
        c.endAction();
        showToast(
          ScaffoldMessenger.of(context),
          context.t('Request sent to the owner', 'Demande envoyée au propriétaire'),
        );
      },
    ),
  );
}

/// The case as a conversation, with its properties editable where they are read.
class _CasePanel extends StatefulWidget {
  const _CasePanel(this.c, this.row, {super.key});
  final CasesController c;
  final SupportCase row;

  @override
  State<_CasePanel> createState() => _CasePanelState();
}

class _CasePanelState extends State<_CasePanel> with LevitStateMixin {
  late final _text = own(TextEditingController());
  late final _internal = own(false.lx);
  late final _sending = own(false.lx);
  late final _changing = own(false.lx);
  late final _error = own(''.lx);
  late final Drafts _drafts;

  @override
  void initState() {
    super.initState();
    // Read now: dispose may not look anything up.
    _drafts = context.drafts;
    _text.addListener(() => _drafts.mark(this, _text.text.trim().isNotEmpty));
  }

  @override
  void dispose() {
    _drafts.mark(this, false);
    super.dispose();
  }

  Future<void> _change(Future<void> Function() change) async {
    if (_changing.value) return;
    final t = context.t;
    _changing.value = true;
    _error.value = '';
    final attention = context.attention;
    final failure = await widget.c.attempt(t, change);
    attention.refresh();
    if (!mounted) return;
    _changing.value = false;
    _error.value = failure ?? '';
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending.value) return;
    final t = context.t;
    _sending.value = true;
    _error.value = '';
    final failure = await widget.c.attempt(
      t,
      () => widget.c.reply(widget.row, text, internal: _internal.value),
    );
    if (!mounted) return;
    _sending.value = false;
    _error.value = failure ?? '';
    if (failure == null) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final row = widget.row;
    final session = context.session;
    final manage = session.can('SUPPORT_MANAGE');
    return Inspector(
      leading: SchoolCrest(row.schoolId, size: 44),
      title: row.subject,
      subtitle: SchoolLink(row.schoolId, crest: false),
      onClose: c.close,
      scroll: false,
      tabs: LWatch(() {
        final busy = _changing();
        return AbsorbPointer(
          absorbing: busy,
          child: Opacity(
            opacity: busy ? .55 : 1,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: !manage
                  ? [
                      context.status(row.status),
                      StatusPill(
                        '${context.t('Priority', 'Priorité')} · ${context.word(row.priority)}',
                        tone: context.tone(row.priority),
                      ),
                    ]
                  : [
                      _Property(
                        label: context.t('Status', 'État'),
                        value: row.status,
                        values: caseStatuses,
                        onChanged: (v) => _change(() => c.update(row, status: v)),
                      ),
                      _Property(
                        label: context.t('Priority', 'Priorité'),
                        value: row.priority,
                        values: casePriorities,
                        onChanged: (v) => _change(() => c.update(row, priority: v)),
                      ),
                      _Assignee(
                        value: row.assigneeId,
                        onChanged: (v) => _change(() => c.update(row, assignee: v)),
                      ),
                    ],
            ),
          ),
        );
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            // Opens on the latest message; a short thread still starts at the top.
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                reverse: true,
                child: Container(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (session.can('SUPPORT_ACCESS')) _CaseAccess(c, row),
                      _Message(
                        author: OperatorName(row.createdBy, style: context.type.labelMedium),
                        kind: context.t('Opened the case', 'A ouvert le dossier'),
                        at: row.createdAt,
                        text: row.description,
                      ),
                      for (final reply in row.replies)
                        _Message(
                          author: OperatorName(
                            reply['authorId'] as String,
                            style: context.type.labelMedium,
                          ),
                          kind: reply['internal'] == true
                              ? context.t('Internal note', 'Note interne')
                              : context.t('Shared with the school', 'Partagé avec l’école'),
                          at: reply['createdAt'] as String,
                          text: reply['text'] as String,
                          internal: reply['internal'] == true,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          LWatch(() {
            final error = _error();
            return error.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, Gap.md),
                    child: Notice(error, tone: Tone.danger, live: true),
                  );
          }),
          if (manage)
            LWatch(() {
              final internal = _internal();
              final colors = context.ed;
              return Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                decoration: BoxDecoration(
                  color: internal ? colors.warnSoft : colors.surface,
                  border: Border(top: BorderSide(color: colors.line)),
                ),
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.enter, meta: true): _send,
                    const SingleActivator(LogicalKeyboardKey.enter, control: true): _send,
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const ValueKey('reply'),
                        controller: _text,
                        minLines: 2,
                        maxLines: 6,
                        maxLength: 5000,
                        buildCounter:
                            (_, {required currentLength, required isFocused, maxLength}) => null,
                        decoration: InputDecoration(
                          hintText: internal
                              ? context.t(
                                  'Write a note only operators can see',
                                  'Écrire une note visible par les opérateurs seulement',
                                )
                              : context.t('Reply to the school', 'Répondre à l’école'),
                        ),
                      ),
                      const SizedBox(height: Gap.sm),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: Gap.sm,
                        runSpacing: Gap.sm,
                        children: [
                          Segmented<bool>(
                            label: context.t('Who can read this', 'Qui peut lire'),
                            value: internal,
                            options: {
                              false: context.t('Reply', 'Réponse'),
                              true: context.t('Internal note', 'Note interne'),
                            },
                            onChanged: (value) => _internal.value = value,
                          ),
                          BusyButton(
                            label: internal
                                ? context.t('Save note', 'Enregistrer la note')
                                : context.t('Send reply', 'Envoyer la réponse'),
                            busy: _sending(),
                            onPressed: _send,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _Property extends StatelessWidget {
  const _Property({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });
  final String label, value;
  final List<String> values;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 220,
    anchor: (context, toggle, open) =>
        _PropertyFace(label: label, value: context.word(value), open: open, onTap: toggle),
    content: (context, close) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        for (final option in values)
          PopoverOption(
            label: context.word(option),
            leading: Icon(
              context.tone(option).icon,
              size: 17,
              color: context.tone(option).ink(context.ed),
            ),
            selected: option == value,
            autofocus: option == value,
            onTap: () {
              close();
              if (option != value) onChanged(option);
            },
          ),
      ],
    ),
  );
}

class _PropertyFace extends StatelessWidget {
  const _PropertyFace({
    required this.label,
    required this.value,
    required this.open,
    required this.onTap,
  });
  final String label, value;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: open,
    child: InkWell(
      borderRadius: BorderRadius.circular(Corner.control),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34, maxWidth: 240),
        padding: const EdgeInsets.fromLTRB(10, 0, 5, 0),
        decoration: BoxDecoration(
          border: Border.all(color: open ? context.ed.primary : context.ed.line),
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(
                  text: '$label  ',
                  style: TextStyle(color: context.ed.muted),
                  children: [
                    TextSpan(
                      text: value,
                      style: TextStyle(color: context.ed.ink, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.labelMedium,
              ),
            ),
            Icon(Icons.expand_more, size: 18, color: context.ed.muted),
          ],
        ),
      ),
    ),
  );
}

class _Assignee extends StatelessWidget {
  const _Assignee({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final directory = context.directory;
    final session = context.session;
    return Popover(
      width: 320,
      anchor: (context, toggle, open) => LWatch(
        () => _PropertyFace(
          label: context.t('Assigned to', 'Responsable'),
          value: value == null
              ? context.t('Nobody', 'Personne')
              : directory.operatorName(value) ?? value!,
          open: open,
          onTap: toggle,
        ),
      ),
      content: (context, close) => LWatch(() {
        final people = directory.operatorsById;
        final me = session.operator?.id;
        void choose(String? id) {
          close();
          if (id != value) onChanged(id);
        }

        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 6),
          children: [
            if (me != null)
              PopoverOption(
                autofocus: true,
                label: context.t('Me', 'Moi'),
                detail: people[me],
                selected: value == me,
                onTap: () => choose(me),
              ),
            PopoverOption(
              label: context.t('Nobody', 'Personne'),
              selected: value == null,
              onTap: () => choose(null),
            ),
            for (final person in people.entries)
              if (person.key != me)
                PopoverOption(
                  label: person.value,
                  leading: Avatar(label: person.value, size: 24),
                  selected: value == person.key,
                  onTap: () => choose(person.key),
                ),
            // Without the operator list, an id is the only way to name someone.
            if (!session.can('USER_READ'))
              Padding(
                padding: const EdgeInsets.all(Gap.md),
                child: TextField(
                  onSubmitted: (text) {
                    if (text.trim().isNotEmpty) choose(text.trim());
                  },
                  decoration: InputDecoration(
                    hintText: context.t(
                      'Another operator’s ID',
                      'Identifiant d’un autre opérateur',
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.author,
    required this.kind,
    required this.at,
    required this.text,
    this.internal = false,
  });
  final Widget author;
  final String kind, at, text;
  final bool internal;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
      decoration: BoxDecoration(
        color: internal ? c.warnSoft : c.wash,
        // The square corner is the tail of the brand's speech ring.
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(14),
          topRight: Radius.circular(14),
          bottomRight: Radius.circular(14),
          bottomLeft: Radius.circular(3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (internal) ...[
                Icon(Icons.visibility_off_outlined, size: 15, color: c.warn),
                const SizedBox(width: 5),
              ],
              Expanded(child: author),
              const SizedBox(width: Gap.sm),
              Tooltip(
                message: context.lang.dateTime(at),
                child: Text(context.lang.ago(at), style: context.type.labelSmall),
              ),
            ],
          ),
          Text(kind, style: context.type.labelSmall!.copyWith(color: internal ? c.warn : c.muted)),
          const SizedBox(height: 6),
          SelectableText(text, style: context.type.bodyMedium!.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}

/// Consent for this case, readable in place once the owner agrees.
class _CaseAccess extends StatelessWidget {
  const _CaseAccess(this.c, this.row);
  final CasesController c;
  final SupportCase row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final me = context.session.operator?.id;
    if (row.settled) return const SizedBox.shrink();
    final grants = [
      for (final grant in c.grants().lastValue ?? const <Grant>[])
        if (grant.operatorId == me && grant.caseId == row.id && grant.schoolId == row.schoolId)
          grant,
    ];
    return GrantExpiry(grants: grants, builder: (context) => _panel(context, grants));
  });

  Widget _panel(BuildContext context, List<Grant> grants) {
    final mine = grants.where((g) => g.state == 'approved' || g.state == 'requested').firstOrNull;
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        border: Border.all(color: context.ed.line),
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lock_clock_outlined, size: 18, color: context.ed.muted),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Text(
                  mine == null
                      ? context.t(
                          'You cannot see this school’s data.',
                          'Vous ne voyez pas les données de cette école.',
                        )
                      : mine.state == 'requested'
                      ? context.t(
                          'Waiting for the owner until ${context.lang.time(mine.expiresAt)}',
                          'En attente du propriétaire jusqu’à ${context.lang.time(mine.expiresAt)}',
                        )
                      : context.t(
                          'You can read until ${context.lang.time(mine.expiresAt)}',
                          'Lecture possible jusqu’à ${context.lang.time(mine.expiresAt)}',
                        ),
                  style: context.type.labelMedium,
                ),
              ),
              if (mine == null)
                TextButton(
                  onPressed: () => c.act('request'),
                  child: Text(context.t('Request access', 'Demander un accès')),
                ),
            ],
          ),
          if (mine != null && mine.readable) ...[
            const SizedBox(height: Gap.sm),
            ConsentedReads(mine),
          ],
        ],
      ),
    );
  }
}
