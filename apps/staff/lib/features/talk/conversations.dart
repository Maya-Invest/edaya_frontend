import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../shared/list_bench.dart';

const _states = ['awaiting_school', 'awaiting_guardian', 'resolved'];

String _state(String? key, Translate t) => switch (key) {
  'awaiting_school' => t('Waiting for the school', 'En attente de l’école'),
  'awaiting_guardian' => t('Waiting for the family', 'En attente de la famille'),
  _ => t('Closed', 'Terminée'),
};

/// Conversations with families, and those of teachers for the people who
/// review them.
class ConversationsPage extends StatelessWidget {
  const ConversationsPage({super.key});

  static Future<ListPage> _load(Workspace work, ListQuery query) async {
    final page = await work.client.listConversations({
      'offset': query.offset,
      'limit': pageSize,
      'order': query['order'] ?? 'latest',
      'destination': ?query['type'],
      'status': ?query['status'],
      if (query.text.isNotEmpty) 'search': query.text,
    });
    final rows = page.list('items');
    return ListPage(
      rows,
      offset: query.offset,
      total: page.i('total'),
      more: rows.isNotEmpty && query.offset + rows.length < page.i('total'),
      extra: page.i('unreadCount'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    bool school(String permission) => work.scopes(permission).any((s) => s is SchoolGrantScope);
    final both = school('SCHOOL_MESSAGES_READ') && school('TEACHER_MESSAGES_REVIEW');
    return ListBench(
      base: '/school/messages',
      title: t('Conversations', 'Conversations'),
      byPath: true,
      panelWidth: 600,
      topics: const ['messages'],
      load: (query) => _load(work, query),
      search: t('Family, student or subject', 'Famille, élève ou objet'),
      labelOf: (row) => '${row.s('guardianName')}, ${row.s('subject')}',
      emptyIcon: Icons.forum_outlined,
      emptyTitle: t('No conversation yet', 'Aucune conversation pour le moment'),
      emptyDetail: t(
        'Families start conversations from their app. They arrive here.',
        'Les familles écrivent depuis leur application. Leurs messages arrivent ici.',
      ),
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {for (final key in _states) key: _state(key, t)},
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
        if (both)
          ChoiceFilter<String>(
            label: t('Written to', 'Adressée à'),
            value: bench.filterOrNull('type'),
            options: {
              'school': t('The school', 'L’école'),
              'teacher': t('A teacher', 'Un enseignant'),
            },
            onChanged: (value) => bench.setFilter({'type': value}),
          ),
        ChoiceFilter<String>(
          label: t('Order', 'Ordre'),
          value: bench.filterOrNull('order'),
          options: {
            'oldest_awaiting': t('Waiting longest first', 'Les plus anciennes attentes d’abord'),
          },
          onChanged: (value) => bench.setFilter({'order': value}),
        ),
      ],
      intro: (context, bench, page) => switch (page?.extra) {
        final int unread when unread > 0 => Text(
          unread == 1
              ? t('1 unread conversation', '1 conversation non lue')
              : t(
                  '${lang.number(unread)} unread conversations',
                  '${lang.number(unread)} conversations non lues',
                ),
          style: context.type.bodySmall,
        ),
        _ => null,
      },
      leading: (context, row) => SizedBox(
        width: 10,
        child: row.on('unread')
            ? Icon(
                Icons.circle,
                size: 9,
                color: context.ed.primary,
                semanticLabel: t('Unread', 'Non lue'),
              )
            : null,
      ),
      columns: [
        Col(
          label: t('Family', 'Famille'),
          flex: 2,
          cell: (_, row) => TwoLine(row.s('guardianName'), row.opt('studentName')),
        ),
        Col(
          label: t('Conversation', 'Conversation'),
          flex: 4,
          from: 480,
          cell: (_, row) =>
              TwoLine(row.s('subject'), row.s('lastMessage').replaceAll(RegExp(r'\s+'), ' ')),
        ),
        if (both)
          Col(
            label: t('Written to', 'Adressée à'),
            flex: 2,
            from: 860,
            cell: (_, row) => Cell(
              row['destination'] == 'teacher'
                  ? row.opt('teacherName') ?? t('A teacher', 'Un enseignant')
                  : t('The school', 'L’école'),
            ),
          ),
        Col(label: t('Status', 'Statut'), width: 184, from: 620, cell: (_, row) => _State(row)),
        Col(
          label: t('Latest', 'Dernier message'),
          width: 124,
          from: 720,
          cell: (_, row) => Cell(lang.ago(row.opt('updatedAt'))),
        ),
      ],
      panel: (context, bench, id, row) => id == null
          ? null
          : LScopedView<Thread>.put(
              () => Thread(context.session, id),
              key: ValueKey(id),
              builder: (context, thread) => _ThreadPanel(bench, thread),
            ),
    );
  }
}

class _State extends StatelessWidget {
  const _State(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) => StatusPill(
    _state(row.opt('status'), context.t),
    tone: switch (row['status']) {
      'awaiting_school' => Tone.warn,
      'awaiting_guardian' => Tone.info,
      _ => Tone.neutral,
    },
  );
}

/// One conversation, kept up to date while it is open.
class Thread extends LevitController with LevitTasksMixin, LevitTimeMixin {
  Thread(this.session, this.id);
  final Session session;
  final String id;

  late final _row = own(LxVar<Json?>(null, isSensitive: true));
  late final _messages = own(LxVar<List<Json>>(const [], isSensitive: true));
  late final _more = own(false.lx);
  late final _older = own(false.lx);
  late final _sending = own(false.lx);
  late final _failure = own(LxVar<Object?>(null));

  Json? get row => _row();
  List<Json> get messages => _messages();
  bool get more => _more();
  bool get loadingOlder => _older();
  bool get sending => _sending();
  Object? get failure => _failure();

  bool may(String action) => row?.obj('allowedActions')[action] == true;

  late final _drafts = TabDrafts(session);
  String get draft => '${_drafts.read('reply-$id')?['text'] ?? ''}';
  void keep(String text) => _drafts.write('reply-$id', text.trim().isEmpty ? null : {'text': text});

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
    startInterval('new messages', const Duration(seconds: 30), (_) => unawaited(load(quiet: true)));
  }

  Future<Json> _read([int? before]) async {
    final page = await session.desk.client.getConversation({
      'conversationId': id,
      'limit': 50,
      'beforeSequence': ?before,
    });
    if (page.obj('conversation')['id'] != id) throw ApiError(403, null);
    return page;
  }

  void _merge(Json page, {required bool latest}) {
    final found = page.list('messages');
    final known = {for (final m in _messages.value) m.i('sequence'): m};
    // A gap means many messages arrived at once: start again from the latest.
    final gap =
        latest &&
        known.isNotEmpty &&
        found.isNotEmpty &&
        found.first.i('sequence') > known.keys.reduce((a, b) => a > b ? a : b) + 1;
    final all = {if (!gap) ...known, for (final m in found) m.i('sequence'): m};
    final order = all.keys.toList()..sort();
    Levit.batch(() {
      _messages.value = [for (final key in order) all[key]!];
      if (latest) _row.value = page.obj('conversation');
      if (!latest || known.isEmpty || gap) _more.value = page.on('hasMore');
      _failure.value = null;
    });
  }

  Future<void> load({bool quiet = false}) => runLatestOrNull<void>('read', (task) async {
    try {
      final page = await _read();
      if (task.isCancelled || isClosed) return;
      _merge(page, latest: true);
      final last = page.list('messages').lastOrNull;
      if (page.obj('conversation').on('unread') && last != null) {
        try {
          await session.desk.client.markConversationRead({
            'conversationId': id,
            'throughSequence': last.i('sequence'),
          });
          session.touch(const ['messages']);
        } catch (_) {
          // It stays unread in the list and is tried again at the next read.
        }
      }
    } catch (error) {
      if (task.isCancelled || isClosed) return;
      // A refusal closes the conversation even when it was already on screen.
      if (!quiet || forbidden(error) || missing(error)) _failure.value = error;
    }
  }, metadata: privateTask);

  Future<void> older() async {
    final first = _messages.value.firstOrNull;
    if (first == null || _older.value) return;
    _older.value = true;
    try {
      final page = await _read(first.i('sequence'));
      if (!isClosed) _merge(page, latest: false);
    } catch (error) {
      if (!isClosed) _failure.value = error;
    } finally {
      if (!isClosed) _older.value = false;
    }
  }

  /// A reply whose answer was lost. Sending the same words again repeats the
  /// same request, so the family never receives them twice.
  ({String text, int version})? _unsure;

  Future<void> reply(String text, {bool close = false}) async {
    final body = text.trim();
    final last = _messages.value.lastOrNull?.i('sequence') ?? 0;
    final version = _unsure?.text == body ? _unsure!.version : _row.value!.i('version');
    _sending.value = true;
    try {
      Json sent;
      try {
        sent = await session.run('reply-conversation', {
          'conversationId': id,
          'expectedVersion': version,
          'body': body,
        });
      } on ApiError catch (error) {
        if (error.status >= 500 || error.status == 408) _unsure = (text: body, version: version);
        rethrow;
      } catch (_) {
        _unsure = (text: body, version: version);
        rethrow;
      }
      _unsure = null;
      keep('');
      if (close) await _resolve(sent.i('version'));
    } on ApiError catch (error) {
      if (error.status == 409) {
        _unsure = null;
        await load();
        // The words may already be there, sent by the attempt that seemed lost.
        final mine = _messages.value.where((m) => m.i('sequence') > last && m['body'] == body);
        if (mine.any((m) => m['authorKind'] == 'staff')) {
          keep('');
          return;
        }
      }
      rethrow;
    } finally {
      if (!isClosed) _sending.value = false;
      session.touch(const ['messages']);
      if (!isClosed) unawaited(load(quiet: true));
    }
  }

  Future<void> _resolve(int version) =>
      session.run('resolve-conversation', {'conversationId': id, 'expectedVersion': version});

  Future<void> resolve() async {
    _sending.value = true;
    try {
      await _resolve(_row.value!.i('version'));
    } finally {
      if (!isClosed) _sending.value = false;
      session.touch(const ['messages']);
      if (!isClosed) await load(quiet: true);
    }
  }
}

class _ThreadPanel extends StatelessWidget {
  const _ThreadPanel(this.bench, this.thread);
  final Bench bench;
  final Thread thread;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final row = thread.row;
    if (thread.failure case final error? when row == null || forbidden(error) || missing(error)) {
      return ReadFailure(bench, error, thread.load);
    }
    if (row == null) {
      return Inspector(title: '', onClose: bench.close, child: const LoadingState());
    }
    final teacher = row['destination'] == 'teacher';
    final waiting = row['status'] == 'awaiting_school';
    return Inspector(
      title: row.s('subject'),
      subtitle: Wrap(
        spacing: Gap.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _Who(row.s('guardianName'), 'guardian', row.opt('guardianId')),
          if (row.opt('studentName') case final name?) ...[
            Text(t('about', 'à propos de')),
            _Who(name, 'student', row.opt('studentId')),
          ],
          if (teacher) ...[
            Text(t('with', 'avec')),
            _Who(row.s('teacherName'), 'teacher', row.opt('teacherId')),
          ],
        ],
      ),
      status: [
        _State(row),
        if (waiting) Text(lang.ago(row.opt('awaitingSince')), style: context.type.bodySmall),
      ],
      onClose: bench.close,
      scroll: false,
      actionsOnTop: true,
      trailing: [
        IconButton(
          tooltip: t('Look for new messages', 'Chercher les nouveaux messages'),
          onPressed: thread.load,
          icon: const Icon(Icons.refresh),
        ),
      ],
      actions: [
        if (thread.may('resolve') && row['status'] != 'resolved')
          AsyncButton(
            label: t('Close the conversation', 'Terminer la conversation'),
            icon: Icons.check,
            onPressed: thread.sending
                ? null
                : () => runNow(
                    context,
                    thread.resolve,
                    done: t('Conversation closed', 'Conversation terminée'),
                  ),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (thread.failure case final error?)
            Notice(
              describeRead(error, t),
              tone: Tone.warn,
              action: TextButton(onPressed: thread.load, child: Text(t('Try again', 'Réessayer'))),
            ),
          Expanded(child: _Messages(thread, ours: teacher ? 'teacher' : 'staff')),
          const SizedBox(height: Gap.sm),
          if (thread.may('reply'))
            _Composer(thread, key: ValueKey(thread.id))
          else
            Notice(
              teacher
                  ? t(
                      'You are reading this conversation. Only the teacher answers it.',
                      'Vous consultez cette conversation. Seul l’enseignant y répond.',
                    )
                  : work.can('SCHOOL_MESSAGES_REPLY')
                  ? t(
                      'Nobody can reply to this conversation right now.',
                      'Il n’est pas possible de répondre à cette conversation pour le moment.',
                    )
                  : t(
                      'You can read this conversation. Replying needs another access right.',
                      'Vous pouvez lire cette conversation. Y répondre demande un autre droit d’accès.',
                    ),
            ),
        ],
      ),
    );
  });
}

class _Who extends StatelessWidget {
  const _Who(this.name, this.kind, this.id);
  final String name, kind;
  final String? id;

  @override
  Widget build(BuildContext context) {
    final may = context.can(switch (kind) {
      'guardian' => 'GUARDIAN_READ',
      'teacher' => 'TEACHER_READ',
      _ => 'STUDENT_READ',
    });
    if (id == null || !may) return Text(name);
    return InkWell(
      onTap: () => context.nav.peek(kind, id!),
      child: Text(
        name,
        style: context.type.bodyMedium!.copyWith(
          color: context.ed.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages(this.thread, {required this.ours});
  final Thread thread;

  /// Whose messages stand on the right.
  final String ours;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final work = context.work;
    final messages = thread.messages;
    String wall(int i) => schoolTime(work, messages[i].opt('createdAt')) ?? '';
    return ListView.builder(
      reverse: true,
      itemCount: messages.length + (thread.more ? 1 : 0),
      itemBuilder: (context, from) {
        final i = messages.length - 1 - from;
        if (i < 0) {
          return Center(
            child: TextButton(
              onPressed: thread.loadingOlder ? null : thread.older,
              child: Text(
                thread.loadingOlder
                    ? t('Loading…', 'Chargement…')
                    : t('Older messages', 'Messages plus anciens'),
              ),
            ),
          );
        }
        final at = wall(i);
        final day = at.split('T').first;
        return Column(
          key: ValueKey(messages[i]['sequence']),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0 || wall(i - 1).split('T').first != day)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.md),
                child: Text(
                  context.lang.longDay(day),
                  textAlign: TextAlign.center,
                  style: context.type.bodySmall,
                ),
              ),
            _Bubble(messages[i], time: at.split('T').last, mine: messages[i]['authorKind'] == ours),
          ],
        );
      },
    );
  });
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message, {required this.time, required this.mine});
  final Json message;
  final String time;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.only(bottom: Gap.sm),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: mine ? c.tint : c.fill,
          borderRadius: BorderRadius.circular(Corner.surface),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${message.s('authorName')} · $time', style: context.type.bodySmall),
            const SizedBox(height: 2),
            SelectableText(
              message.s('body'),
              style: context.type.bodyMedium!.copyWith(color: mine ? c.onTint : c.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// The reply box. What is typed stays with the conversation until it is sent,
/// so opening another one loses nothing.
class _Composer extends StatefulWidget {
  const _Composer(this.thread, {super.key});
  final Thread thread;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> with LevitStateMixin {
  late final _text = own(TextEditingController(text: widget.thread.draft));
  late final _filled = own(LxVar(_text.text.trim().isNotEmpty));
  late final _failure = own(LxVar<String?>(null));

  Future<void> _send({bool close = false}) async {
    final thread = widget.thread;
    final text = _text.text;
    if (text.trim().isEmpty || thread.sending) return;
    _failure.value = null;
    final error = await context.attempt(() => thread.reply(text, close: close));
    if (!mounted) return;
    // Sent, even when closing the conversation afterwards failed.
    if (thread.draft.isEmpty && _text.text == text) {
      _text.clear();
      _filled.value = false;
    }
    _failure.value = error == '' ? null : error;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return LWatch(() {
      final busy = widget.thread.sending;
      final ready = _filled() && !busy;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failure() case final message?) ...[
            Notice(message, tone: Tone.warn, live: true),
            const SizedBox(height: Gap.sm),
          ],
          CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, control: true): _send,
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): _send,
            },
            child: TextField(
              controller: _text,
              enabled: !busy,
              minLines: 2,
              maxLines: 8,
              maxLength: 10000,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                  currentLength < 9000 ? null : Text('$currentLength / $maxLength'),
              onChanged: (value) {
                widget.thread.keep(value);
                _filled.value = value.trim().isNotEmpty;
              },
              decoration: InputDecoration(
                hintText: t('Write your reply', 'Écrivez votre réponse'),
                semanticCounterText: '',
              ),
            ),
          ),
          const SizedBox(height: Gap.sm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              if (widget.thread.may('resolve'))
                TextButton(
                  onPressed: ready ? () => _send(close: true) : null,
                  child: Text(t('Send and close', 'Envoyer et terminer')),
                ),
              Tooltip(
                message: t('Ctrl or ⌘ + Enter', 'Ctrl ou ⌘ + Entrée'),
                child: BusyButton(
                  label: t('Send', 'Envoyer'),
                  busy: busy,
                  onPressed: ready ? _send : null,
                ),
              ),
            ],
          ),
        ],
      );
    });
  }
}
