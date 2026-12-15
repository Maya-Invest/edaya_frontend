import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/school_profile/assets/school_asset_service.dart';
import 'package:edaya_staff/features/school_profile/assets/school_assets.dart';
import 'package:edaya_staff/features/school_profile/assets/school_assets_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Session extends StaffSession {
  _Session(super.auth, this.active);
  Workspace? active;
  @override
  Workspace? get work => active;
  @override
  AuthUser? get account => active?.account;
}

class _Fixture implements Transport {
  _Fixture({bool manager = true}) {
    final member = Membership({
      'schoolId': 'school',
      'actorId': 'staff',
      'schoolName': 'Test',
    });
    work = Workspace(
      member,
      {},
      null,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'staff',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          if (manager)
            const ActionGrant(
              permission: 'SCHOOL_LIFECYCLE_MANAGE',
              scopes: [SchoolGrantScope()],
              source: GrantSource.owner,
            ),
        ],
      ),
      SchoolClient(this),
      const AuthUser(id: 'u', email: 'owner@example.test'),
      [member],
    );
  }
  static const origin = 'http://127.0.0.1:14985';
  final school = <String, dynamic>{
    'id': 'school',
    'logoAttachmentId': 'old',
    'stampAttachmentId': 'other',
    'publicBrandingPurposes': ['school.logo'],
  };
  final calls = <String>[];
  final writes = <Json>[];
  final patches = <Json>[];
  final transfers = <http.Request>[];
  final busy = <bool>[];
  var refreshes = 0;
  late final Workspace work;
  late final _Session session;
  var putStatus = 204;
  String url = '$origin/core/files/memory/link';
  Completer<void>? delayed;
  AssetFile? file = AssetFile(
    'image.png',
    'image/png',
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );
  late final auth = AuthClient(
    baseUrl: origin,
    client: MockClient((request) async {
      transfers.add(request);
      if (request.method == 'GET') return http.Response.bytes(file!.bytes, 200);
      await delayed?.future;
      return http.Response('', putStatus);
    }),
  );
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    calls.add(path);
    if (method == 'GET') return {'downloadUrl': url} as T;
    final body = options!.body as Json;
    writes.add(body);
    if (path.endsWith('create-school-issuance-asset-upload')) {
      return {
            'status': 'pending_upload',
            'attachmentId': 'fresh',
            'storageKey': 'key',
            'uploadUrl': url,
          }
          as T;
    }
    if (path.endsWith('clear-school-issuance-asset')) {
      return {'id': 'school'} as T;
    }
    return body as T;
  }

  Future<bool> save(Json patch) async {
    patches.add(patch);
    return true;
  }

  Future<void> refresh() async {
    refreshes++;
  }

  SchoolAssetsController mount() {
    final scope = LevitTestScope();
    addTearDown(scope.close);
    session = scope.put(() => _Session(auth, work));
    return scope.put(
      () => SchoolAssetsController(
        work,
        session,
        true,
        save,
        refresh,
        busy.add,
        pick: () async => file,
      ),
    );
  }
}

void main() {
  test(
    'image MIME, magic and exact byte limits precede network requests',
    () async {
      final f = _Fixture();
      final c = f.mount();
      for (final file in [
        AssetFile('name', 'image/gif', Uint8List(10)),
        AssetFile('name', 'image/png', Uint8List(80)),
        AssetFile('name', 'image/webp', Uint8List(AssetFile.max + 1)),
        AssetFile('name', 'image/jpeg', Uint8List(0)),
        AssetFile('../file', 'image/jpeg', Uint8List.fromList([255, 216, 255])),
      ]) {
        f.file = file;
        await c.upload(f.school, SchoolAsset.stamp);
        expect(c.issue, isNotNull);
      }
      expect(f.calls, isEmpty);
      expect(f.transfers, isEmpty);
      AssetFile.validate('image/webp', AssetFile.max);
    },
  );
  test(
    'signed uploads, explicit retry and a fresh replacement identity',
    () async {
      final f = _Fixture()..putStatus = 503;
      final c = f.mount();
      await c.upload(f.school, SchoolAsset.logo);
      expect(c.issue, AssetIssue.unavailable);
      expect(f.refreshes, 0);
      expect(f.calls, hasLength(1));
      f.putStatus = 204;
      await c.upload(f.school, SchoolAsset.logo);
      expect(f.writes[1]['attachmentId'], 'fresh');
      expect(f.writes.last, containsPair('purpose', 'school.logo'));
      expect(f.writes.last, containsPair('ownerId', 'school'));
      expect(f.refreshes, 1);
      expect(c.saved, SchoolAsset.logo);
      await c.upload(f.school, SchoolAsset.logo);
      expect(f.writes[3].containsKey('attachmentId'), isFalse);
      expect(f.busy, [true, false, true, false, true, false]);
      final req = f.transfers.last;
      expect(req.headers['Authorization'], isNull);
      expect(req.headers['Content-Type'], 'image/png');
      expect(req.followRedirects, isFalse);
      expect(req.bodyBytes, f.file!.bytes);
    },
  );
  test('cross-origin or unrelated grants are never fetched', () async {
    final f = _Fixture();
    final c = f.mount();
    for (final url in [
      'https://bad.example/core/files/memory/link',
      '${_Fixture.origin}/core/entities/staff',
    ]) {
      f.url = url;
      await c.upload(f.school, SchoolAsset.signature);
      expect(c.issue, AssetIssue.unavailable);
      await expectLater(
        c.service.preview('old'),
        throwsA(AssetIssue.unavailable),
      );
    }
    expect(f.transfers, isEmpty);
  });
  test(
    'duplicate gestures and workspace replacement cannot complete a late upload',
    () async {
      final f = _Fixture()..delayed = Completer();
      final c = f.mount();
      final original = c.upload(f.school, SchoolAsset.logo);
      await Future<void>.delayed(Duration.zero);
      expect(f.transfers, hasLength(1));
      final next = c.upload(f.school, SchoolAsset.crest);
      f.session.active = null;
      f.delayed!.complete();
      await Future.wait([original, next]);
      expect(f.calls, hasLength(1));
      expect(f.refreshes, 0);
      expect(c.details(f.school), isEmpty);
    },
  );
  test(
    'read-only members see public images only and cannot issue commands',
    () async {
      final f = _Fixture(manager: false);
      final c = f.mount();
      expect(
        c.details(f.school).where((e) => e.preview != null).single.kind,
        SchoolAsset.logo,
      );
      await c.publish(f.school, SchoolAsset.logo, false);
      await c.upload(f.school, SchoolAsset.logo);
      await c.remove(f.school, SchoolAsset.logo, () async => true);
      expect(f.patches, isEmpty);
      expect(f.calls, isEmpty);
    },
  );
  testWidgets(
    'a scoped preview retries once and hides bytes on workspace change',
    (tester) async {
      final f = _Fixture()..url = 'https://invalid.test/image';
      f.school.remove('stampAttachmentId');
      final lifecycle = LevitScopeLifecycleController();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            scope.put<StaffSession>(() => f.session = _Session(f.auth, f.work));
          },
          child: MaterialApp(
            theme: edayaWebTheme(dark: false),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SchoolAssets(
                  work: f.work,
                  school: f.school,
                  editing: true,
                  save: f.save,
                  refresh: f.refresh,
                  onBusy: f.busy.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final retry = find.byTooltip('Retry preview');
      final preview = tester
          .element(retry)
          .levit
          .find<AssetPreviewController>();
      expect(f.calls, hasLength(1));
      expect(f.transfers, isEmpty);
      f.url = '${_Fixture.origin}/core/files/memory/link';
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(preview.image, orderedEquals(f.file!.bytes));
      expect(f.calls, hasLength(2));
      expect(f.transfers, hasLength(1));
      f.session.active = null;
      expect(preview.image, isNull);
      preview.load();
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
      expect(preview.isDisposed, isTrue);
      expect(f.calls, hasLength(2));
    },
  );
  test(
    'only present branding assets can be published, removal needs confirmation',
    () async {
      final f = _Fixture();
      final c = f.mount();
      await c.publish(f.school, SchoolAsset.crest, true);
      await c.publish(f.school, SchoolAsset.stamp, true);
      await c.publish(f.school, SchoolAsset.signature, true);
      await c.publish({...f.school, 'id': 'other'}, SchoolAsset.logo, false);
      expect(f.patches, isEmpty);
      await c.publish(
        {...f.school, 'crestAttachmentId': 'present'},
        SchoolAsset.crest,
        true,
      );
      expect(f.patches.single, {
        'publicBrandingPurposes': ['school.logo', 'school.crest'],
      });
      await c.remove(f.school, SchoolAsset.logo, () async => false);
      expect(f.calls, isEmpty);
      await c.remove(f.school, SchoolAsset.logo, () async => true);
      expect(f.writes.single, {'purpose': 'school.logo'});
      expect(f.refreshes, 1);
    },
  );
  testWidgets(
    'compact asset editor wraps at 200% and opens a bounded removal confirmation',
    (tester) async {
      final f = _Fixture();
      final lifecycle = LevitScopeLifecycleController();
      tester.view.physicalSize = const Size(320, 840);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) =>
              scope.put<StaffSession>(() => _Session(f.auth, f.work)),
          child: MaterialApp(
            theme: edayaWebTheme(dark: false),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SchoolAssets(
                  work: f.work,
                  school: f.school,
                  editing: true,
                  save: f.save,
                  refresh: f.refresh,
                  onBusy: f.busy.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('Make private'), findsOneWidget);
      expect(find.text('Make public'), findsNothing);
      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(f.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
    },
  );
}
