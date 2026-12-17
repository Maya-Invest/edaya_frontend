import 'package:edaya_shared/src/ui/scoped_editor.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/edaya_tokens.g.dart';
import '../../l10n/l10n_extension.dart';
import 'profile_photo_config.dart';
import 'profile_photo_encode.dart';

Future<Uint8List?> showProfilePhotoCropPage(
  BuildContext context, {
  required Uint8List source,
  required int maxBytes,
}) {
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute(
      builder: (_) => ProfilePhotoCropPage(source: source, maxBytes: maxBytes),
    ),
  );
}

class ProfilePhotoCropPage extends StatefulWidget {
  const ProfilePhotoCropPage({
    super.key,
    required this.source,
    this.maxBytes = defaultProfilePhotoMaxBytes,
  });

  final Uint8List source;
  final int maxBytes;

  @override
  State<ProfilePhotoCropPage> createState() => _ProfilePhotoCropPageState();
}

class _ProfilePhotoCropPageDraft {
  var busy = false;
}

class _ProfilePhotoCropPageState
    extends
        ScopedEditorState<ProfilePhotoCropPage, _ProfilePhotoCropPageDraft> {
  @override
  _ProfilePhotoCropPageDraft createDraft() => _ProfilePhotoCropPageDraft();

  String _limit(BuildContext context) {
    final bytes = widget.maxBytes;
    final french = context.tr.localeName == 'fr';
    final wholeMebibytes = bytes % defaultProfilePhotoMaxBytes == 0;
    final count = NumberFormat.decimalPattern(
      context.tr.localeName,
    ).format(wholeMebibytes ? bytes ~/ defaultProfilePhotoMaxBytes : bytes);
    final unit = wholeMebibytes
        ? (french ? 'Mio' : 'MiB')
        : (french ? 'octets' : 'bytes');
    return '$count $unit';
  }

  var _turns = 0;

  Future<void> _confirm() async {
    if (draft.busy) {
      return;
    }
    editor.edit((draft) => draft.busy = true);
    try {
      final encoded = encodeProfilePhotoJpeg(
        widget.source,
        rotationTurns: _turns,
        maxBytes: widget.maxBytes,
      );
      if (mounted && editor.isCurrent) {
        Navigator.of(context).pop(encoded);
      }
    } on ProfilePhotoTooLargeException {
      if (mounted && editor.isCurrent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr.profilePhotoTooLarge(_limit(context))),
          ),
        );
      }
    } finally {
      if (mounted && editor.isCurrent) {
        editor.edit((draft) => draft.busy = false);
      }
    }
  }

  @override
  Widget buildEditor(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr.profilePhotoCropTitle)),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          children: [
            Text(context.tr.profilePhotoCropHint(_limit(context))),
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    EdayaTokens.radiusOverlay,
                  ),
                  child: Transform.rotate(
                    angle: _turns * 1.5707963267948966,
                    child: Image.memory(
                      widget.source,
                      fit: BoxFit.cover,
                      width: 280,
                      height: 280,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: draft.busy
                  ? null
                  : () => editor.edit((draft) => _turns = (_turns + 1) % 4),
              icon: const Icon(Icons.rotate_right),
              label: Text(context.tr.profilePhotoRotate),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: draft.busy ? null : _confirm,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
              ),
              child: draft.busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.tr.profilePhotoConfirmCrop),
            ),
          ],
        ),
      ),
    );
  }
}
