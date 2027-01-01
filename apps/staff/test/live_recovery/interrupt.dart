import 'package:http/http.dart' as http;

/// Lose only the answer. Rust has finished processing the real payment.
class DropReceipt extends http.BaseClient {
  DropReceipt(this.command);
  final String command;
  final _http = http.Client();
  bool _dropped = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _http.send(request);
    if (!_dropped &&
        request.url.path == '/core/commands/$command' &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      await response.stream.drain<void>();
      _dropped = true;
      throw http.ClientException('Connection interrupted');
    }
    return response;
  }

  @override
  void close() => _http.close();
}
