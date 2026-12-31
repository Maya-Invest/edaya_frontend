import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// The angle of the crossbar in the EDAYA mark. Crests, the loader and the
/// navigation marker all reuse it.
const markAngle = -19.3 * math.pi / 180;

/// A school's identity drawn with the ring and crossbar of the EDAYA mark.
///
/// The ring carries information: it closes as setup advances, and it turns
/// gray with the crossbar laid over it when access is suspended.
class Crest extends StatelessWidget {
  const Crest({
    super.key,
    required this.seed,
    required this.name,
    this.progress = 1,
    this.suspended = false,
    this.size = 36,
  });

  final String seed;
  final String name;
  final double progress;
  final bool suspended;
  final double size;

  static String initials(String name) {
    final words = name
        .split(RegExp(r"[\s\-’']+"))
        .where(
          (w) =>
              // "École EDAYA — Cocody": a dash between words is not a name.
              w.startsWith(RegExp(r'[\p{L}\p{N}]', unicode: true)) &&
              !const {
                'de',
                'du',
                'des',
                'la',
                'le',
                'les',
                'et',
                'of',
                'the',
              }.contains(w.toLowerCase()),
        )
        .toList();
    if (words.isEmpty) return '?';
    // "Lycée Les Cocotiers" is recognised by its name, not by "Lycée".
    final picked = words.length > 1 ? words.sublist(words.length - 2) : words;
    return picked.map((w) => w.characters.first.toUpperCase()).join();
  }

  static int hash(String seed) => seed.codeUnits.fold(7, (h, unit) => (h * 31 + unit) & 0x3fffffff);

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Amber and red stay out: next to a status they would read as a warning.
    final tones = [
      (c.primary, c.tint),
      (dark ? Ed.sky : const Color(0xFF1E40AF), c.infoSoft),
      (dark ? c.outline : Ed.slate, c.fill),
    ];
    final (tone, soft) = tones[hash(seed) % tones.length];
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _CrestPainter(
          tone: suspended ? c.outline : tone,
          track: suspended ? c.fill : soft,
          progress: suspended ? 1 : progress.clamp(.06, 1),
          slash: suspended ? c.danger : null,
        ),
        child: SizedBox.square(
          dimension: size,
          child: suspended
              ? null
              : Center(
                  child: Text(
                    initials(name),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontFamilyFallback: const ['Inter'],
                      fontWeight: FontWeight.w600,
                      fontSize: size * .31,
                      height: 1,
                      color: c.ink,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _CrestPainter extends CustomPainter {
  const _CrestPainter({
    required this.tone,
    required this.track,
    required this.progress,
    this.slash,
  });

  final Color tone, track;
  final double progress;
  final Color? slash;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .095;
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, paint..color = track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      // The mark opens just below its crossbar.
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      paint..color = tone,
    );
    if (slash case final color?) {
      final arm = Offset.fromDirection(markAngle, radius * .5);
      canvas.drawLine(
        center - arm,
        center + arm,
        paint
          ..color = color
          ..strokeWidth = stroke * 1.35,
      );
    }
  }

  @override
  bool shouldRepaint(_CrestPainter old) =>
      old.tone != tone || old.track != track || old.progress != progress || old.slash != slash;
}

/// Initials for a person. Square corners keep people distinct from schools.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.label, this.size = 32, this.muted = false});

  final String label;
  final double size;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final local = label.split('@').first.split(RegExp(r'[._\-\s]+'));
    final text = local
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: muted ? c.fill : c.tint,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: Text(
          text.isEmpty ? '?' : text,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
            fontSize: size * .38,
            height: 1,
            color: muted ? c.muted : c.onTint,
          ),
        ),
      ),
    );
  }
}

/// The brand ring turning once per wait.
class Loader extends StatefulWidget {
  const Loader({super.key, this.size = 28, this.color});

  final double size;
  final Color? color;

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _LoaderPainter(widget.color ?? context.ed.primary),
    ),
  );
}

class _LoaderPainter extends CustomPainter {
  const _LoaderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .15;
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      .25,
      math.pi * 2 - .85,
      false,
      paint,
    );
    final arm = Offset.fromDirection(markAngle, radius);
    canvas.drawLine(center - arm * .35, center + arm, paint);
  }

  @override
  bool shouldRepaint(_LoaderPainter old) => old.color != color;
}
