import '../../app/workspace_navigation.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:levit_flutter/levit_flutter.dart';
import 'package:signature/signature.dart';

import 'signature_encode.dart';

String signatureSessionKey(AppSessionController session) {
  final grants = session.grants.value;
  return '${session.user.value?.id}|${grants?.schoolId}|${grants?.kind}|${grants?.actorId}';
}

class SignatureEditorPage extends StatefulWidget {
  const SignatureEditorPage({
    super.key,
    required this.session,
    required this.identity,
    this.source,
    this.onComplete,
  });
  final AppSessionController session;
  final String identity;
  final img.Image? source;
  final ValueChanged<Uint8List?>? onComplete;

  @override
  State<SignatureEditorPage> createState() => _SignatureEditorPageState();
}

class _SignatureEditorPageDraft {
  img.Image? source;
  Uint8List? sourceBytes;
  bool exporting = false;
}

class _SignatureEditorPageState
    extends ScopedEditorState<SignatureEditorPage, _SignatureEditorPageDraft> {
  @override
  _SignatureEditorPageDraft createDraft() => _SignatureEditorPageDraft();

  final _signature = SignatureController(
    penStrokeWidth: 2.5,
    penColor: EdayaTokens.lightCardForeground,
    exportPenColor: EdayaTokens.lightCardForeground,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  );
  late final List<LxWorker<Object?>> _workers;

  Rect? _crop;
  Offset? _cropStart;
  bool _leaving = false;
  bool _confirmingClose = false;

  @override
  void initState() {
    super.initState();
    _signature.addListener(_inkChanged);
    draft.source = widget.source;
    if (draft.source != null) {
      draft.sourceBytes = Uint8List.fromList(img.encodePng(draft.source!));
    }
    void changed() {
      if ((!mounted || !editor.isCurrent) ||
          _leaving ||
          signatureSessionKey(widget.session) == widget.identity) {
        return;
      }
      _leaving = true;
      editor.edit((draft) {
        _signature.clear();
        draft.source = null;
        draft.sourceBytes = null;
        _crop = null;
      });
      if (widget.onComplete != null) {
        widget.onComplete!(null);
      } else {
        Navigator.of(context).pop();
      }
    }

    _workers = [
      LxWorker(widget.session.user, (_) => changed()),
      LxWorker(widget.session.grants, (_) => changed()),
    ];
  }

  @override
  void dispose() {
    for (final worker in _workers) {
      unawaited(Future.sync(worker.dispose));
    }
    _signature.removeListener(_inkChanged);
    _signature.dispose();
    draft.sourceBytes = null;
    draft.source = null;
    super.dispose();
  }

  void _inkChanged() {
    if ((mounted && editor.isCurrent) && !_leaving) editor.edit((draft) {});
  }

  Offset _point(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0.0, 1.0),
    (point.dy / size.height).clamp(0.0, 1.0),
  );

  Future<void> _use() async {
    if (_leaving ||
        draft.exporting ||
        signatureSessionKey(widget.session) != widget.identity) {
      return;
    }
    editor.edit((draft) => draft.exporting = true);
    _signature.disabled = true;
    try {
      final source = draft.source;
      final Uint8List bytes;
      if (source == null) {
        final drawn = await _signature.toPngBytes();
        if ((!mounted || !editor.isCurrent) ||
            _leaving ||
            signatureSessionKey(widget.session) != widget.identity) {
          return;
        }
        if (drawn == null) throw const FormatException('SIGNATURE_EMPTY');
        bytes = encodeSignatureImage(decodeSignatureImage(drawn));
      } else {
        bytes = encodeSignatureImage(source, crop: _crop);
      }
      if ((!mounted || !editor.isCurrent) ||
          _leaving ||
          signatureSessionKey(widget.session) != widget.identity) {
        return;
      }
      _leaving = true;
      if (widget.onComplete != null) {
        widget.onComplete!(bytes);
      } else {
        Navigator.of(context).pop(bytes);
      }
    } catch (_) {
      if ((mounted && editor.isCurrent) && !_leaving) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr.teacherSignatureTooLarge)),
        );
      }
    } finally {
      if ((mounted && editor.isCurrent) && !_leaving) {
        _signature.disabled = false;
        editor.edit((draft) => draft.exporting = false);
      }
    }
  }

  @override
  Widget buildEditor(BuildContext context) {
    final source = draft.source;
    final hasInk = _signature.isNotEmpty;
    return PopScope(
      canPop: _leaving || (!hasInk && draft.source == null && !draft.exporting),
      onPopInvokedWithResult: (popped, _) async {
        if (popped || _leaving || draft.exporting || _confirmingClose) return;
        _confirmingClose = true;
        final discard = await confirmWorkspaceDiscard(context);
        if (!mounted || !editor.isCurrent) return;
        _confirmingClose = false;
        if (!discard) return;
        editor.edit((draft) => _leaving = true);
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          closeWorkspaceSheet(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: widget.onComplete == null
              ? null
              : IconButton(
                  tooltip: context.tr.cancel,
                  icon: const Icon(Icons.close),
                  onPressed: () => widget.onComplete!(null),
                ),
          title: Text(
            source == null
                ? context.tr.teacherSignatureDraw
                : context.tr.teacherSignatureChooseImage,
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  source == null
                      ? context.tr.teacherSignatureDrawHint
                      : context.tr.teacherSignatureCropHint,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final ratio = source == null
                            ? 1024 / 360
                            : source.width / source.height;
                        final width = math.min(
                          constraints.maxWidth,
                          constraints.maxHeight * ratio,
                        );
                        final size = Size(width, width / ratio);
                        return SizedBox(
                          width: size.width,
                          height: size.height,
                          child: Semantics(
                            label: source == null
                                ? context.tr.teacherSignatureDrawHint
                                : context.tr.teacherSignatureCropHint,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                EdayaTokens.radiusControl,
                              ),
                              child: source == null
                                  ? Signature(
                                      key: const ValueKey(
                                        'signature-editor-surface',
                                      ),
                                      controller: _signature,
                                      width: size.width,
                                      height: size.height,
                                      backgroundColor: EdayaTokens.lightCard,
                                    )
                                  : GestureDetector(
                                      key: const ValueKey(
                                        'signature-editor-surface',
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      onPanStart: (details) =>
                                          editor.edit((draft) {
                                            final point = _point(
                                              details.localPosition,
                                              size,
                                            );
                                            _cropStart = Offset(
                                              point.dx * source.width,
                                              point.dy * source.height,
                                            );
                                            _crop = null;
                                          }),
                                      onPanUpdate: (details) =>
                                          editor.edit((draft) {
                                            if (_cropStart == null) return;
                                            final point = _point(
                                              details.localPosition,
                                              size,
                                            );
                                            _crop = Rect.fromPoints(
                                              _cropStart!,
                                              Offset(
                                                point.dx * source.width,
                                                point.dy * source.height,
                                              ),
                                            );
                                          }),
                                      onPanEnd: (_) => editor.edit((draft) {
                                        if (_crop != null &&
                                            (_crop!.width < 4 ||
                                                _crop!.height < 4)) {
                                          _crop = null;
                                        }
                                      }),
                                      child: ColoredBox(
                                        color: EdayaTokens.lightCard,
                                        child: CustomPaint(
                                          foregroundPainter: _CropPainter(
                                            _crop,
                                            Size(
                                              source.width.toDouble(),
                                              source.height.toDouble(),
                                            ),
                                            Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                          ),
                                          child: Image.memory(
                                            draft.sourceBytes!,
                                            fit: BoxFit.fill,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (source == null) ...[
                      OutlinedButton.icon(
                        onPressed: !_signature.canUndo || draft.exporting
                            ? null
                            : _signature.undo,
                        icon: const Icon(Icons.undo),
                        label: Text(context.tr.teacherSignatureUndo),
                      ),
                      OutlinedButton.icon(
                        onPressed: _signature.isEmpty || draft.exporting
                            ? null
                            : _signature.clear,
                        icon: const Icon(Icons.clear),
                        label: Text(context.tr.teacherSignatureClear),
                      ),
                    ] else ...[
                      OutlinedButton.icon(
                        onPressed: () => editor.edit((draft) {
                          draft.source = img.copyRotate(source, angle: 90);
                          draft.sourceBytes = Uint8List.fromList(
                            img.encodePng(draft.source!),
                          );
                          _crop = null;
                        }),
                        icon: const Icon(Icons.rotate_right),
                        label: Text(context.tr.profilePhotoRotate),
                      ),
                      OutlinedButton(
                        onPressed: _crop == null
                            ? null
                            : () => editor.edit((draft) => _crop = null),
                        child: Text(context.tr.teacherSignatureResetCrop),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: !draft.exporting && (source != null || hasInk)
                      ? _use
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                  ),
                  child: Text(context.tr.teacherSignatureUse),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.crop, this.sourceSize, this.color);
  final Rect? crop;
  final Size sourceSize;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (crop == null) return;
    final selection = Rect.fromLTRB(
      crop!.left / sourceSize.width * size.width,
      crop!.top / sourceSize.height * size.height,
      crop!.right / sourceSize.width * size.width,
      crop!.bottom / sourceSize.height * size.height,
    );
    final outside = Path()
      ..addRect(Offset.zero & size)
      ..addRect(selection)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(outside, Paint()..color = color.withValues(alpha: 0.25));
    canvas.drawRect(
      selection,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) =>
      crop != oldDelegate.crop ||
      color != oldDelegate.color ||
      sourceSize != oldDelegate.sourceSize;
}
