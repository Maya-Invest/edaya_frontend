import 'cancellable_transport.dart';
import 'effective_grants.dart';
import 'entity_resource.dart';
import 'generated/client_bindings.dart';
import 'paths.dart';
import 'transport.dart';

class SchoolClient {
  SchoolClient(this._transport)
    : _entities = {
        for (final entry in ClientBindings.entities.entries)
          entry.key: EntityResource(
            _transport,
            entry.value.publicName,
            publicOperations: entry.value.publicOperations,
          ),
      };

  final Transport _transport;
  final Map<String, EntityResource> _entities;

  Map<String, EntityResource> get entities => _entities;

  /// The same client for work that can become outdated: its reads stop when
  /// [cancelled] completes, its changes are always sent. A stopped read throws,
  /// so the caller first asks whether it was cancelled.
  SchoolClient cancelledBy(Future<void> cancelled) =>
      SchoolClient(CancellableTransport(_transport, cancelled));

  Future<Map<String, dynamic>> runCommand(
    String publicName,
    Map<String, dynamic> payload,
  ) {
    return _transport.request<Map<String, dynamic>>(
      'POST',
      schoolApiPath(['commands', publicName]),
      options: TransportRequestOptions(body: payload),
    );
  }

  /// Executes a command whose documented response is an array of records.
  /// Use this for batch commands instead of the object-returning [runCommand].
  Future<List<Map<String, dynamic>>> runListCommand(
    String publicName,
    Map<String, dynamic> payload,
  ) async {
    final rows = await _transport.request<List<dynamic>>(
      'POST',
      schoolApiPath(['commands', publicName]),
      options: TransportRequestOptions(body: payload),
    );
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<Map<String, dynamic>> runGetQuery(
    String path,
    Map<String, dynamic> payload, {
    Future<void>? abortTrigger,
  }) {
    final keys = payload.keys.where((key) => payload[key] != null).toList()
      ..sort();
    final uri = Uri(
      path: path,
      queryParameters: keys.isEmpty
          ? null
          : {for (final key in keys) key: payload[key].toString()},
    );
    return _transport.request<Map<String, dynamic>>(
      'GET',
      uri.toString(),
      options: TransportRequestOptions(abortTrigger: abortTrigger),
    );
  }

  Future<Map<String, dynamic>> runQuery(
    String publicName,
    Map<String, dynamic> payload,
  ) => runQueryWithAbort(publicName, payload);

  Future<Map<String, dynamic>> runQueryWithAbort(
    String publicName,
    Map<String, dynamic> payload, {
    Future<void>? abortTrigger,
  }) {
    return _transport.request<Map<String, dynamic>>(
      'POST',
      schoolApiPath(['queries', publicName]),
      options: TransportRequestOptions(
        body: payload,
        abortTrigger: abortTrigger,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> authorizationProfiles() async {
    final response = await _transport.request<Map<String, dynamic>>(
      'GET',
      schoolApiPath(['authorization', 'profiles']),
    );
    final rows = response['profiles'];
    if (rows is! List) {
      return const [];
    }
    return [
      for (final row in rows)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  /// Reads external delivery choices for the active school and recipient profile.
  Future<Map<String, dynamic>> businessPreferences() =>
      requestRoute('GET', schoolApiPath(['me', 'messaging']));

  Future<Map<String, dynamic>> updateBusinessPreferences(
    Map<String, dynamic> changes,
  ) => requestRoute(
    'POST',
    schoolApiPath(['me', 'messaging', 'preferences']),
    body: changes,
  );

  Future<String> startBusinessContact(
    String kind,
    String value,
    String locale,
  ) async {
    final response = await requestRoute<Map<String, dynamic>>(
      'POST',
      schoolApiPath(['me', 'messaging', 'verify']),
      body: {'kind': kind, 'value': value, 'locale': locale},
    );
    return response['challenge'] as String;
  }

  Future<Map<String, dynamic>> confirmBusinessContact(
    String challenge,
    String code,
  ) => requestRoute(
    'POST',
    schoolApiPath(['me', 'messaging', 'confirm']),
    body: {'challenge': challenge, 'code': code},
  );

  Future<EffectiveGrantsResponse> effectiveGrants() async {
    final response = await _transport.request<Map<String, dynamic>>(
      'GET',
      schoolApiPath(['authorization', 'effective-grants']),
    );
    return EffectiveGrantsResponse.fromJson(response);
  }

  /// Lists an entity collection by public API name, including legacy routes
  /// that are no longer present in generated bindings.
  Future<List<Map<String, dynamic>>> listEntityByPublicName(
    String publicName, [
    EntityQuery? query,
  ]) {
    return EntityResource(_transport, publicName).list(query);
  }

  Future<Map<String, dynamic>> getEntityByPublicName(
    String publicName,
    String id,
  ) {
    return EntityResource(_transport, publicName).get(id);
  }

  Future<T> requestRoute<T>(String method, String path, {Object? body}) {
    return _transport.request<T>(
      method,
      path.startsWith('/') ? path : '/$path',
      options: body == null ? null : TransportRequestOptions(body: body),
    );
  }

  Future<Map<String, dynamic>> getDownloadUrl({required String attachmentId}) {
    return _transport.request<Map<String, dynamic>>(
      'GET',
      schoolApiPath(['files', attachmentId, 'download-url']),
    );
  }
}

SchoolClient createSchoolClient(Transport transport) => SchoolClient(transport);
