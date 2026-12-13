import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../config/api_base_url_config.dart';
import '../demo/demo_store.dart';
import '../demo/demo_transport.dart';
import '../demo/demo_document.dart';
import 'package:go_router/go_router.dart';

import 'workspace_context.dart';

typedef SchoolClientFactory = api.SchoolClient Function();

/// Native apps mint school JWTs from the stored renewal credential.
/// Flutter web has no renewal credential; Identity issues the JWT from the
/// browser cookie session instead.
bool canIssueSchoolAccessToken(AuthClient authClient) =>
    edayaHttpUsesBrowserCredentials || authClient.renewalCredential != null;

api.SchoolClient createEdayaSchoolClient(
  AuthClient authClient, {
  bool Function()? isCurrent,
  Future<void> Function(String asset, String title)? openDocument,
  String? Function()? getAcademicYearId,
  String? Function()? getActorKind,
  String? Function()? getActorId,
  String? Function()? getSchoolId,
  api.Transport Function(api.Transport)? decorateTransport,
}) {
  if (authClient is DemoAuthClient) {
    final local = DemoTransport(authClient.store, getAcademicYearId);
    return DemoSchoolClient(
      decorateTransport?.call(local) ?? local,
      authClient.store,
      openDocument: openDocument,
    );
  }
  final transport = api.HttpTransport(
    baseUrl: ApiBaseUrlConfig.apiBaseUrl,
    client: authClient.businessHttpClient,
    directoryCache: authClient.directoryCache,
    getAccessToken: ({required Uri resource}) async {
      if (!canIssueSchoolAccessToken(authClient)) {
        return null;
      }
      if (isCurrent?.call() == false) throw StaleWorkspace();
      final token = await authClient.getAccessToken(resource: resource);
      if (isCurrent?.call() == false) throw StaleWorkspace();
      return token;
    },
    invalidateAccessToken: authClient.invalidateAccessToken,
    getAcademicYearId: getAcademicYearId,
    getActorKind: getActorKind,
    getActorId: getActorId,
    getSchoolId: getSchoolId,
  );
  return api.createSchoolClient(
    decorateTransport?.call(transport) ?? transport,
  );
}

/// Registers a [SchoolClientFactory] that resolves the academic-year header at
/// call time. Bind child scopes to their original selection so even a client
/// created late by an old callback cannot adopt a newer workspace.
void registerSchoolClientFactory(
  LevitScope scope, {
  required String? Function() getAcademicYearId,
  bool bindToWorkspace = false,
  String? Function()? getActorKind,
  String? Function()? getActorId,
  String? Function()? getSchoolId,
  api.Transport Function(api.Transport)? decorateTransport,
}) {
  final bound = bindToWorkspace
      ? scope.findOrNull<WorkspaceContext>()?.capture()
      : null;
  scope.put<SchoolClientFactory>(
    () => () {
      final current = bound ?? scope.findOrNull<WorkspaceContext>()?.capture();
      final year = getAcademicYearId();
      final kind = getActorKind?.call();
      final actor = getActorId?.call();
      final school = getSchoolId?.call();
      bool valid() =>
          !scope.isClosing && !scope.isDisposed && (current?.call() ?? true);
      return createEdayaSchoolClient(
        scope.find<AuthClient>(),
        isCurrent: valid,
        openDocument: (asset, title) async {
          if (!valid()) return;
          await showDemoDocument(scope.find<GoRouter>(), asset, title);
        },
        getAcademicYearId: () => year,
        getActorKind: () => kind,
        getActorId: () => actor,
        getSchoolId: () => school,
        decorateTransport: (transport) {
          final guarded = WorkspaceTransport(transport, valid);
          return decorateTransport?.call(guarded) ?? guarded;
        },
      );
    },
  );
}
