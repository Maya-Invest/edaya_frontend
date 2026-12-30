import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/action_bar.dart';
import 'live_session_controller.dart';
import 'logbook_page.dart';
import 'session_logbook_draft_storage.dart';

/// What was done in the lesson, as families and colleagues will read it.
class LogbookView extends StatelessWidget {
  const LogbookView({super.key, required this.controller});

  final LiveSessionController controller;

  @override
  Widget build(BuildContext context) => LWatch(() => _build(context));

  Widget _build(BuildContext context) {
    final c = controller;
    final t = context.tr;
    final note =
        c.officialLogbook.value ?? const StructuredLogbookContent(content: '');
    final programme = {
      for (final chapter in c.subjectMatters.value) chapter.id: chapter.name,
    };
    final chapters = c.savedChapterProgress;
    final drafts = c.logbookDrafts.value;
    final pending = c.pendingLogbook.value;
    final proposed = pending == null
        ? null
        : decodeStructuredSessionNote(pending['sessionNote'] as String?);
    final effective = c.editableChapterProgress;
    final available = {
      for (final entry in programme.entries)
        if (!chapters.containsKey(entry.key) &&
            !effective.containsKey(entry.key))
          entry.key: entry.value,
    };
    final linked = {
      ...programme.keys,
      ...chapters.keys,
      ...effective.keys,
    }.where((id) => chapters.containsKey(id) || effective.containsKey(id));
    final validated = c.logbookValidated.value;
    final action = validated
        ? t.rollRequestChange
        : note.isEmpty
        ? words(context, 'Remplir le cahier', 'Fill in the logbook')
        : t.rollEditBook;
    void editNote() =>
        _open(context, title: action, initial: c.generalEditorValue());
    final message = c.logbookMessage.value;
    return Column(
      children: [
        Expanded(
          child: MobileWidth(
            child: ListView(
              key: PageStorageKey('logbook-${c.sessionId}'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (message.isNotEmpty) ...[
                  MobileNote(icon: Icons.info_outline, text: message),
                  const SizedBox(height: 12),
                ],
                if (drafts.containsKey('general')) ...[
                  MobileNote(
                    tone: MobileTone.warning,
                    icon: Icons.edit_note,
                    text: t.rollLocalDraft,
                    action: words(context, 'Reprendre', 'Continue'),
                    onAction: editNote,
                  ),
                  const SizedBox(height: 12),
                ],
                MobileSection(
                  title: t.bookGeneral,
                  child: note.isEmpty && proposed == null
                      ? MobileNote(
                          icon: Icons.menu_book_outlined,
                          text: words(
                            context,
                            'Rien n’est encore écrit pour ce cours.',
                            'Nothing is written for this lesson yet.',
                          ),
                        )
                      : MobileCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 14,
                            children: [
                              _Field(
                                t.rollContent,
                                note.content,
                                proposed?.content,
                                always: true,
                              ),
                              _Field(
                                t.rollObjectives,
                                note.objectives.join('\n'),
                                proposed?.objectives.join('\n'),
                              ),
                              _Field(
                                t.rollHomework,
                                note.homework ?? '',
                                proposed == null
                                    ? null
                                    : proposed.homework ?? '',
                                always: true,
                              ),
                              _Field(
                                t.rollFamilySummary,
                                note.familySummary ?? '',
                                proposed == null
                                    ? null
                                    : proposed.familySummary ?? '',
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 20),
                MobileSection(
                  title: t.bookChapters,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      if (c.historicalChapters.isNotEmpty || linked.isNotEmpty)
                        MobileRows(
                          children: [
                            for (final MapEntry(key: id, value: notes)
                                in c.historicalChapters.entries)
                              MobileRow(
                                icon: Icons.history,
                                title: programme[id] ?? t.chapterFallback,
                                subtitle: [
                                  t.logbookReference,
                                  ?notes,
                                ].join(' · '),
                              ),
                            for (final id in linked)
                              _chapter(
                                context,
                                id,
                                programme: programme,
                                chapters: chapters,
                                effective: effective,
                                pending: pending != null,
                                draft: drafts.containsKey('chapter:$id'),
                              ),
                          ],
                        ),
                      if (available.isEmpty)
                        MobileNote(
                          icon: Icons.route_outlined,
                          text: programme.isEmpty
                              ? t.bookNoProgramme
                              : t.bookAllLinked,
                        )
                      else ...[
                        if (linked.isEmpty)
                          MobileNote(
                            icon: Icons.route_outlined,
                            text: words(
                              context,
                              'Reliez ce cours au programme pour suivre son avancée.',
                              'Link this lesson to the curriculum to follow its progress.',
                            ),
                          ),
                        if (available.keys.any(
                          (id) => drafts.containsKey('chapter:$id'),
                        ))
                          MobileNote(
                            tone: MobileTone.warning,
                            icon: Icons.edit_note,
                            text: t.rollLocalDraft,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ActionBar(
          child: _Actions(
            children: [
              if (available.isNotEmpty)
                OutlinedButton.icon(
                  key: const ValueKey('logbook-add-chapter'),
                  onPressed: () => _open(
                    context,
                    title: t.bookAddChapter,
                    initial: null,
                    choices: available,
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(t.bookAddChapter),
                ),
              FilledButton.icon(
                key: const ValueKey('logbook-edit'),
                onPressed: editNote,
                icon: const Icon(Icons.edit_outlined),
                label: Text(action),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chapter(
    BuildContext context,
    String id, {
    required Map<String, String> programme,
    required Map<String, bool> chapters,
    required Map<String, bool?> effective,
    required bool pending,
    required bool draft,
  }) {
    final c = controller;
    final t = context.tr;
    final name = programme[id] ?? t.chapterFallback;
    String state(bool? finished) => finished == null
        ? '—'
        : finished
        ? t.logbookFinishedHere
        : t.logbookCovered;
    final lines = [
      if (chapters.containsKey(id)) state(chapters[id]),
      ?c.officialChapterNotes(id),
      if (pending && c.proposedChapterNotes(id) != c.officialChapterNotes(id))
        '${t.workflowCorrectionPending} · ${c.proposedChapterNotes(id) ?? '—'}',
      if (pending && effective[id] != chapters[id])
        '${t.workflowCorrectionPending} · ${state(effective[id])}',
      if (draft) t.rollLocalDraft,
    ];
    return MobileRow(
      key: ValueKey('chapter-$id'),
      icon: chapters[id] == true ? Icons.check_circle_outline : Icons.timelapse,
      iconColor: chapters[id] == true ? MobileColors.of(context).ok : null,
      title: name,
      subtitle: lines.isEmpty ? null : lines.join('\n'),
      maxSubtitleLines: 6,
      onTap: !programme.containsKey(id)
          ? null
          : () => _open(
              context,
              title: t.bookEditChapter(name),
              initial: _chapterValue(id),
              choices: programme,
            ),
    );
  }

  LogbookEdit _chapterValue(String id) => controller.chapterEditorValue(id);

  Future<void> _open(
    BuildContext context, {
    required String title,
    required LogbookEdit? initial,
    Map<String, String> choices = const {},
  }) async {
    final c = controller;
    final failure = context.tr.logbookNotSaved;
    var saved = false;
    await showWorkspaceEditor<void>(
      context: context,
      title: title,
      builder: (_, finish) => LogbookForm(
        initial: initial,
        choices: choices,
        chapterValue: _chapterValue,
        validated: c.logbookValidated.value,
        onDraft: c.persistDraft,
        onSave: (edit) async {
          if (!await c.saveLogbook(edit)) {
            return c.logbookMessage.value.isEmpty
                ? failure
                : c.logbookMessage.value;
          }
          saved = true;
          return null;
        },
        close: () => finish(null),
      ),
    );
    // Acknowledged writes already updated the session and its saved drafts.
    if (!saved && context.mounted) await c.load();
  }
}

/// Side by side, or stacked when the words need the width.
class _Actions extends StatelessWidget {
  const _Actions({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        children.length > 1 && (box.maxWidth < 380 || mobileLargeText(context))
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: children.reversed.toList(),
          )
        : Row(
            spacing: 10,
            children: [for (final child in children) Expanded(child: child)],
          ),
  );
}

class _Field extends StatelessWidget {
  const _Field(this.title, this.official, this.proposal, {this.always = false});

  final String title, official;
  final String? proposal;

  /// Worth saying even when there is none.
  final bool always;

  @override
  Widget build(BuildContext context) {
    final changed = proposal != null && proposal != official;
    if (official.trim().isEmpty && !always && !changed) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final label = theme.textTheme.labelLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    String shown(String text) => text.trim().isEmpty
        ? words(context, 'Non renseigné', 'Not filled in')
        : text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(title, style: label),
        Text(shown(official), style: theme.textTheme.bodyLarge),
        if (changed) ...[
          const SizedBox(height: 4),
          MobileStatus(
            tone: MobileTone.warning,
            icon: Icons.hourglass_empty,
            label: context.tr.workflowCorrectionPending,
          ),
          Text(shown(proposal!), style: theme.textTheme.bodyLarge),
        ],
      ],
    );
  }
}
