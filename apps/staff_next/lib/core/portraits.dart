import 'dart:async';
import 'dart:typed_data';

import 'package:levit_flutter/levit_flutter.dart';

import 'json.dart';
import 'person_photos.dart';
import 'session.dart';
import 'workspace.dart';

/// Photos already fetched for the open school.
///
/// A list asks for many at once, so student photos wait one turn of the event
/// loop and are granted in a single request.
class Portraits extends LevitController {
  Portraits(this.session);
  final Session session;

  Workspace? _work;
  final _kept = <String, Future<Uint8List?>>{};
  final _asked = <(String, String), Completer<Uint8List?>>{};

  static String? attachmentOf(String? path) =>
      RegExp(r'^/core/files/([a-zA-Z0-9_-]+)/content$').firstMatch(path ?? '')?.group(1);

  /// The photo behind [path], or null when there is none to show.
  Future<Uint8List?> of(String? path, {String? studentId}) {
    final work = session.work;
    final attachment = attachmentOf(path);
    if (work == null || attachment == null) return Future.value();
    if (!identical(_work, work)) {
      _work = work;
      _kept.clear();
    }
    return _kept.putIfAbsent(attachment, () {
      if (studentId == null) return _single(work, path!);
      if (_asked.isEmpty) scheduleMicrotask(() => unawaited(_grant(work)));
      return _asked.putIfAbsent((studentId, attachment), Completer.new).future;
    });
  }

  PersonPhotos _photos(Workspace work, String kind, String actor) =>
      PersonPhotos(work, session.auth, kind, actor, () {
        if (!identical(session.work, work)) throw StateError('School changed');
      });

  Future<Uint8List?> _single(Workspace work, String path) async {
    try {
      return await _photos(work, 'staff', '').photo(path);
    } catch (_) {
      return null;
    }
  }

  Future<void> _grant(Workspace work) async {
    final asked = {..._asked};
    _asked.clear();
    final wanted = asked.keys.toList();
    for (var i = 0; i < wanted.length; i += 50) {
      final batch = wanted.skip(i).take(50).toList();
      var grants = const <Json>[];
      try {
        final answer = await work.client.runQuery('get-student-portrait-grants', {
          'photos': [
            for (final (student, photo) in batch) {'studentId': student, 'attachmentId': photo},
          ],
        });
        grants = answer.list('grants');
      } catch (_) {
        // Initials stand in for photos that cannot be read.
      }
      await Future.wait([
        for (final key in batch)
          () async {
            final grant = grants.where((g) => g['attachmentId'] == key.$2).firstOrNull;
            Uint8List? bytes;
            if (grant != null) {
              try {
                bytes = await _photos(work, 'student', key.$1).fetch(grant.s('downloadUrl'));
              } catch (_) {}
            }
            asked[key]!.complete(bytes);
          }(),
      ]);
    }
  }
}
