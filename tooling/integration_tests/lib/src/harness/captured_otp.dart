import 'dart:convert';
import 'dart:io';

/// Reads only the injected local transport mailbox; never contacts a provider.
Future<String> capturedOtp(
  String destination,
  String channel,
  DateTime since,
) async {
  final message = await _capturedMessage(destination, channel, since);
  return (message['token'] ?? message['code']) as String;
}

/// Follow both canonical and historical deliveries without using routing hints.
Future<String> capturedInvitationRoute(
  String destination,
  DateTime since,
) async {
  final message = await _capturedMessage(
    destination,
    'invitation_email',
    since,
  );
  final link = Uri.parse(message['inviteUrl'] as String);
  if (link.pathSegments.length != 3 ||
      link.pathSegments.first != 'invite' ||
      link.pathSegments.last != message['token']) {
    throw StateError('Expected a profile invitation');
  }
  return link.path;
}

Future<Map<String, dynamic>> _capturedMessage(
  String destination,
  String channel,
  DateTime since,
) async {
  final path = Platform.environment['EDAYA_TEST_OTP_FILE'];
  if (path == null || path.isEmpty) {
    throw StateError('Required OTP transport capture is not configured');
  }
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    final file = File(path);
    if (await file.exists()) {
      final rows = (await file.readAsLines())
          .where((line) => line.isNotEmpty)
          .map((line) => jsonDecode(line) as Map<String, dynamic>);
      final match = rows
          .where(
            (row) =>
                row['destination'] == destination &&
                row['channel'] == channel &&
                (row['deliveredAt'] as int) >= since.millisecondsSinceEpoch,
          )
          .lastOrNull;
      if (match != null) return match;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('Required captured OTP was not delivered through $channel');
}
