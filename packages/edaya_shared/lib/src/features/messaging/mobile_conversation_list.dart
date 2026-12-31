import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/edaya_tokens.g.dart';
import '../../demo/school_clock.dart';
import '../../l10n/l10n_extension.dart';
import '../../mobile/mobile_components.dart';
import '../../mobile/mobile_theme.dart';

/// Who wrote or what it is about, when, and the first words. Used for
/// conversations and for notices inside the mobile frame.
class MobileMessageRow extends StatelessWidget {
  const MobileMessageRow({
    super.key,
    required this.leading,
    required this.title,
    required this.preview,
    required this.onTap,
    this.subject,
    this.at,
    this.unread = false,
    this.status,
    this.previewLines = 1,
  });

  final Widget leading;
  final String title, preview;
  final String? subject;
  final DateTime? at;
  final bool unread;
  final Widget? status;
  final int previewLines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final large = mobileLargeText(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      fontSize: MobileText.detail,
      height: 1.4,
      color: scheme.onSurfaceVariant,
    );
    final when = at == null
        ? null
        : Text(
            _when(context, at!),
            style: quiet?.copyWith(
              color: unread ? scheme.primary : null,
              fontWeight: unread ? FontWeight.w600 : null,
            ),
          );
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: leading),
              const SizedBox(width: EdayaTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: MobileText.row,
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (!large && when != null) ...[
                          const SizedBox(width: 8),
                          when,
                        ],
                      ],
                    ),
                    if (large) ?when,
                    if (subject != null)
                      Text(
                        subject!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: unread ? FontWeight.w600 : null,
                        ),
                      ),
                    if (preview.isNotEmpty)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              preview,
                              maxLines: previewLines,
                              overflow: TextOverflow.ellipsis,
                              style: quiet,
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 10),
                            Icon(
                              Icons.circle,
                              size: 10,
                              color: scheme.primary,
                              semanticLabel: context.tr.messagingUnread,
                            ),
                          ],
                        ],
                      ),
                    if (status != null) ...[const SizedBox(height: 8), status!],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Today's messages by the hour, older ones by the day.
  static String _when(BuildContext context, DateTime at) {
    final local = at.toLocal();
    final now = SchoolClock.of(LScope.of(context)).read().toLocal();
    return DateUtils.isSameDay(local, now)
        ? context.formatTimeOfDay(at)
        : context.formatShortDate(at);
  }
}

/// The other side of a conversation: a person's initials, or the school.
class MobileContactAvatar extends StatelessWidget {
  const MobileContactAvatar({super.key, this.name, this.icon});

  final String? name;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = (name ?? '').trim().split(RegExp(r'\s+'));
    final initials = [
      if (words.first.isNotEmpty) words.first.characters.first,
      if (words.length > 1) words.last.characters.first,
    ].join().toUpperCase();
    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      child: icon != null || initials.isEmpty
          ? Icon(icon ?? Icons.person_outline, size: 20)
          : Text(
              initials,
              textScaler: TextScaler.noScaling,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
    );
  }
}

/// Where an enquiry stands, said to the person reading it.
class MobileEnquiryStatus extends StatelessWidget {
  const MobileEnquiryStatus(this.status, {super.key, required this.guardian});

  final Object? status;
  final bool guardian;

  static bool known(Object? status) => const {
    'awaiting_school',
    'awaiting_guardian',
    'resolved',
  }.contains(status);

  @override
  Widget build(BuildContext context) => switch (status) {
    'awaiting_guardian' => MobileStatus(
      tone: MobileTone.warning,
      icon: Icons.reply,
      label: !guardian
          ? context.tr.messagingAwaitingGuardian
          : Localizations.localeOf(context).languageCode == 'fr'
          ? 'Votre réponse est attendue'
          : 'Your reply is awaited',
    ),
    'resolved' => MobileStatus(
      tone: MobileTone.success,
      label: context.tr.messagingResolved,
    ),
    _ => MobileStatus(
      icon: Icons.hourglass_empty,
      label: context.tr.messagingAwaitingSchool,
    ),
  };
}
