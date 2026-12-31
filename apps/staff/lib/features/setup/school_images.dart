import 'dart:typed_data';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart' as browser;
import '../../core/errors.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import 'setup_column.dart';

/// Images printed on what the school issues.
enum SchoolImage {
  logo(('Logo', 'Logo')),
  crest(('Crest', 'Blason')),
  stamp(('Stamp', 'Cachet')),
  signature(('Signature', 'Signature'));

  const SchoolImage(this.label);
  final (String, String) label;

  String get purpose => 'school.$name';
  String get slot => '${name}AttachmentId';

  /// The others are only ever printed.
  bool get canBePublic => this == logo || this == crest;
}

const _limit = 1048576;

/// What the file really is, whatever its name says.
bool _isImage(String type, Uint8List bytes) {
  bool starts(List<int> magic, [int at = 0]) =>
      bytes.length >= at + magic.length &&
      [for (var i = 0; i < magic.length; i++) bytes[at + i] == magic[i]].every((same) => same);
  return switch (type) {
    'image/jpeg' => starts([255, 216, 255]),
    'image/png' => starts([137, 80, 78, 71, 13, 10, 26, 10]),
    'image/webp' => starts('RIFF'.codeUnits) && starts('WEBP'.codeUnits, 8),
    _ => false,
  };
}

/// The server grants an address for one transfer. Nothing is sent anywhere
/// else, and the session is never forwarded.
Future<Uint8List> _transfer(Session session, String link, [browser.PickedFile? file]) async {
  final url = Uri.parse(link);
  if (url.origin != Uri.parse(session.auth.baseUrl).origin ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      !url.path.startsWith('/core/files/memory/')) {
    throw const FormatException('Unexpected image location');
  }
  final request = http.Request(file == null ? 'GET' : 'PUT', url)..followRedirects = false;
  if (file != null) {
    request.headers['Content-Type'] = file.type;
    request.bodyBytes = file.bytes;
  }
  final response = await http.Response.fromStream(
    await session.auth.businessHttpClient.send(request),
  );
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw ApiError(response.statusCode, null);
  }
  return response.bodyBytes;
}

class SchoolImages extends StatelessWidget {
  const SchoolImages(this.school, {super.key, required this.edits});
  final Json school;
  final bool edits;

  static String note(Translate t) => t(
    'Printed on report cards and certificates. PNG, JPEG or WebP, up to 1 MB. Changes apply at once.',
    'Imprimés sur les bulletins et certificats. PNG, JPEG ou WebP, 1 Mo au plus. Les changements sont immédiats.',
  );

  @override
  Widget build(BuildContext context) {
    final public = (school['publicBrandingPurposes'] as List? ?? const []).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final image in SchoolImage.values)
          _ImageRow(
            image,
            school,
            edits: edits,
            public: public.contains(image.purpose),
            key: ValueKey(image),
          ),
      ],
    );
  }
}

class _ImageRow extends StatefulWidget {
  const _ImageRow(this.image, this.school, {super.key, required this.edits, required this.public});
  final SchoolImage image;
  final Json school;
  final bool edits, public;

  @override
  State<_ImageRow> createState() => _ImageRowState();
}

class _ImageRowState extends State<_ImageRow> with LevitStateMixin {
  late final _busy = own(LxVar(false));

  Future<void> _do(Future<bool> Function() change) async {
    if (_busy.value) return;
    final messenger = ScaffoldMessenger.of(context);
    final t = context.lang.t;
    final session = context.session;
    _busy.value = true;
    try {
      if (await change()) {
        showToast(messenger, t('Saved.', 'Enregistré.'), tone: Tone.ok);
        session.touch(const ['school-profile']);
      }
    } catch (error) {
      showToast(messenger, describeError(error, t), tone: Tone.danger);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  Future<bool> _choose() async {
    final t = context.lang.t;
    final session = context.session;
    final work = context.work;
    final image = widget.image;
    final file = await browser.pickFile('image/png,image/jpeg,image/webp');
    if (file == null) return false;
    if (file.bytes.isEmpty || file.bytes.length > _limit) {
      throw Refusal(t('Choose an image of 1 MB or less.', 'Choisissez une image de 1 Mo au plus.'));
    }
    if (!_isImage(file.type, file.bytes)) {
      throw Refusal(
        t('Choose a PNG, JPEG or WebP image.', 'Choisissez une image PNG, JPEG ou WebP.'),
      );
    }
    final details = {
      'purpose': image.purpose,
      'fileName': file.name,
      'mimeType': file.type,
      'sizeBytes': file.bytes.length,
    };
    final slot = await session.run('create-school-issuance-asset-upload', details);
    await _transfer(session, slot.s('uploadUrl'), file);
    await session.run('complete-school-issuance-asset-upload', {
      ...details,
      'id': slot.s('attachmentId'),
      'schoolId': work.schoolId,
      'ownerKind': 'school',
      'ownerId': work.schoolId,
      'storageKey': slot.s('storageKey'),
      'status': 'ready',
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    final image = widget.image;
    final id = widget.school.opt(image.slot);
    final name = t(image.label.$1, image.label.$2);
    final public = widget.public && id != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: LWatch(() {
        final busy = _busy();
        return Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.md,
          runSpacing: Gap.sm,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.ed.fill,
                borderRadius: BorderRadius.circular(Corner.control),
              ),
              child: busy
                  ? const Loader()
                  : id == null
                  ? Icon(Icons.image_outlined, color: context.ed.muted)
                  : !widget.edits && !public
                  ? Icon(Icons.lock_outline, color: context.ed.muted)
                  : Reads<Uint8List>(
                      key: ValueKey(id),
                      load: () async {
                        final grant = await work.client.getDownloadUrl(attachmentId: id);
                        return _transfer(session, grant['downloadUrl'] as String);
                      },
                      waiting: const Loader(),
                      failed: (context, _, retry) => IconButton(
                        tooltip: t('Show again', 'Réafficher'),
                        onPressed: retry,
                        icon: const Icon(Icons.refresh),
                      ),
                      builder: (_, bytes) => Image.memory(
                        bytes,
                        width: 56,
                        height: 56,
                        fit: BoxFit.contain,
                        cacheWidth: 168,
                        excludeFromSemantics: true,
                      ),
                    ),
            ),
            SizedBox(
              // The buttons stand where the values of the other cards do.
              width: setupLabels(context) - 64 - Gap.md,
              child: TwoLine(
                name,
                id == null
                    ? t('No image', 'Aucune image')
                    : public
                    ? t('Shown to families', 'Visible par les familles')
                    : t('Only on documents', 'Uniquement sur les documents'),
              ),
            ),
            if (widget.edits) ...[
              OutlinedButton(
                onPressed: busy ? null : () => _do(_choose),
                child: Text(
                  id == null
                      ? t('Choose an image', 'Choisir une image')
                      : t('Replace', 'Remplacer'),
                ),
              ),
              if (id != null && image.canBePublic)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => _do(() async {
                          final others = {
                            for (final purpose
                                in (widget.school['publicBrandingPurposes'] as List? ?? const []))
                              '$purpose',
                          }..remove(image.purpose);
                          await session.run('update-school-configuration', {
                            'schoolId': work.schoolId,
                            'publicBrandingPurposes': [...others, if (!public) image.purpose],
                          });
                          return true;
                        }),
                  child: Text(
                    public
                        ? t('Hide from families', 'Masquer aux familles')
                        : t('Show to families', 'Montrer aux familles'),
                  ),
                ),
              if (id != null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final sure = await confirm(
                            context,
                            title: t('Remove the image “$name”?', 'Retirer l’image « $name » ?'),
                            detail: t(
                              'It will no longer be printed on new documents.',
                              'Elle ne figurera plus sur les nouveaux documents.',
                            ),
                            action: t('Remove', 'Retirer'),
                            danger: true,
                          );
                          if (!sure) return;
                          await _do(() async {
                            await session.run('clear-school-issuance-asset', {
                              'purpose': image.purpose,
                            });
                            return true;
                          });
                        },
                  child: Text(t('Remove', 'Retirer')),
                ),
            ],
          ],
        );
      }),
    );
  }
}
