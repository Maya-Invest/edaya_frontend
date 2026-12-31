import 'dart:typed_data';

import 'package:edaya_shared/profile_photo.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart' as browser;
import '../../core/errors.dart';
import '../../core/person_photos.dart';
import '../../core/scope.dart';

/// A person's photo, or their initials while there is none.
class Portrait extends StatefulWidget {
  const Portrait(this.row, {super.key, this.size = 32, this.student = false, this.muted = false});

  final Json row;
  final double size;
  final bool student, muted;

  @override
  State<Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<Portrait> {
  String? _path;
  Future<Uint8List?>? _bytes;

  void _read() {
    final path = widget.row.opt('photoUrl');
    if (path == _path) return;
    _path = path;
    _bytes = path == null
        ? null
        : context.portraits.of(path, studentId: widget.student ? widget.row.id : null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _read();
  }

  @override
  void didUpdateWidget(Portrait old) {
    super.didUpdateWidget(old);
    _read();
  }

  @override
  Widget build(BuildContext context) {
    final initials = Avatar(label: personName(widget.row), size: widget.size, muted: widget.muted);
    if (_bytes == null) return initials;
    return FutureBuilder(
      future: _bytes,
      builder: (context, read) => read.data == null
          ? initials
          : ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.size * .28),
                child: Image.memory(
                  read.data!,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context)).round(),
                  errorBuilder: (_, _, _) => initials,
                ),
              ),
            ),
    );
  }
}

/// Chooses, turns and sends a photo. [save] receives the stored path.
Future<void> changePhoto(
  BuildContext context, {
  required String kind,
  required String actor,
  required Future<void> Function(String path) save,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final t = context.lang.t;
  final session = context.session;
  final work = context.work;
  try {
    final file = await browser.pickFile('image/png,image/jpeg,image/webp');
    if (file == null || !context.mounted) return;
    if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(file.type)) {
      throw Refusal(
        t('Choose a JPEG, PNG or WebP image.', 'Choisissez une image JPEG, PNG ou WebP.'),
      );
    }
    final turns = await showLevitDialog<int>(
      context: context,
      builder: (_) => _PhotoPreview(file.bytes),
    );
    if (turns == null) return;
    final photos = PersonPhotos(work, session.auth, kind, actor, () {
      if (!identical(session.work, work)) throw StateError('School changed');
    });
    final bytes = encodeProfilePhotoJpeg(
      file.bytes,
      rotationTurns: turns,
      maxBytes: await photos.photoLimit(),
    );
    await save(await photos.savePhoto(bytes));
    showToast(messenger, t('Photo saved.', 'Photo enregistrée.'));
  } on ProfilePhotoTooLargeException {
    showToast(
      messenger,
      t(
        'This photo is too large. Choose a smaller one.',
        'Photo trop lourde. Choisissez-en une plus petite.',
      ),
      tone: Tone.danger,
    );
  } catch (error) {
    showToast(messenger, describeError(error, t), tone: Tone.danger);
  }
}

class _PhotoPreview extends StatefulWidget {
  const _PhotoPreview(this.bytes);
  final Uint8List bytes;

  @override
  State<_PhotoPreview> createState() => _PhotoPreviewState();
}

class _PhotoPreviewState extends State<_PhotoPreview> with LevitStateMixin {
  late final _turns = own(0.lx);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Use this photo?', 'Utiliser cette photo ?')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LWatch(
          () => RotatedBox(
            quarterTurns: _turns(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Corner.surface),
              child: Image.memory(widget.bytes, width: 220, height: 220, fit: BoxFit.cover),
            ),
          ),
        ),
        const SizedBox(height: Gap.md),
        TextButton.icon(
          onPressed: () => _turns.value = (_turns.value + 1) % 4,
          icon: const Icon(Icons.rotate_right),
          label: Text(context.t('Turn', 'Pivoter')),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel', 'Annuler')),
      ),
      FilledButton(
        autofocus: true,
        onPressed: () => Navigator.pop(context, _turns.value),
        child: Text(context.t('Use photo', 'Utiliser la photo')),
      ),
    ],
  );
}

/// Ways to reach someone, each one click away.
class Contacts extends StatelessWidget {
  const Contacts(this.row, {super.key});
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final messenger = ScaffoldMessenger.of(context);
    final ways = [
      for (final key in const ['phone', 'alternativePhone'])
        if (row.opt(key) case final value?) (Icons.phone_outlined, value, 'tel:'),
      if (row.opt('email') case final value?) (Icons.mail_outline, value, 'mailto:'),
    ];
    if (ways.isEmpty) {
      return Text(
        t('No phone or email address', 'Ni téléphone ni courriel'),
        style: context.type.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (icon, value, scheme) in ways)
          Row(
            children: [
              Icon(icon, size: 17, color: context.ed.muted),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: () => browser.leaveTo('$scheme${value.replaceAll(' ', '')}'),
                    child: Text(value, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
              IconButton(
                tooltip: t('Copy $value', 'Copier $value'),
                iconSize: 17,
                onPressed: () {
                  browser.copyText(value);
                  showToast(messenger, t('Copied.', 'Copié.'));
                },
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
      ],
    );
  }
}

/// The life cycle of a person's record.
class PersonStatus extends StatelessWidget {
  const PersonStatus(this.status, {super.key});
  final String? status;

  static String name(String? status, String Function(String en, String fr) t) => switch (status) {
    'active' => t('Active', 'Actif'),
    'inactive' => t('Inactive', 'Inactif'),
    'graduated' => t('Graduated', 'Diplômé'),
    'archived' => t('Archived', 'Archivé'),
    null || '' => '—',
    final other => other,
  };

  @override
  Widget build(BuildContext context) => StatusPill(
    name(status, context.t),
    tone: switch (status) {
      'active' => Tone.ok,
      'inactive' => Tone.warn,
      'graduated' => Tone.info,
      _ => Tone.neutral,
    },
  );
}

const relationships = ['mother', 'father', 'legal_guardian', 'grandparent', 'parent', 'other'];

String relationshipName(String? key, String Function(String en, String fr) t) => switch (key) {
  'mother' => t('Mother', 'Mère'),
  'father' => t('Father', 'Père'),
  'legal_guardian' => t('Legal guardian', 'Responsable légal'),
  'grandparent' => t('Grandparent', 'Grand-parent'),
  'other' => t('Other', 'Autre'),
  null || '' || 'parent' => t('Parent', 'Parent'),
  final other => other,
};

/// Identifiers are typed by hand on paper, so only plain characters fit.
String? Function(String value) checkIdentifier(String Function(String en, String fr) t) =>
    (value) => RegExp(r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$').hasMatch(value) && value.length <= 20
    ? null
    : t(
        'Use up to 20 letters and digits, with hyphens between them.',
        'Utilisez au plus 20 lettres et chiffres, séparés par des tirets.',
      );

String? Function(String value) checkEmail(String Function(String en, String fr) t) =>
    (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
    ? null
    : t('Check this email address.', 'Vérifiez cette adresse courriel.');

/// The server answers 0 when a student has no mark at all. A real average of
/// 0 cannot be told apart from it, so neither is shown as a result.
num? studentAverage(Json row) => row.n('average') == 0 ? null : row.n('average');
