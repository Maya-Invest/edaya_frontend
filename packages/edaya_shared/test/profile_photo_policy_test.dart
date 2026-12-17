import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/src/features/profile_photo/profile_photo_upload.dart';
import 'package:flutter_test/flutter_test.dart';

class _PolicyTransport implements Transport {
  Object? cap = 524288;
  bool active = true;
  bool fail = false;
  int reads = 0;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    expect(path, '/core/school-administration/capabilities');
    reads++;
    if (fail) throw StateError('unavailable');
    return <String, dynamic>{'active': active, 'profilePhotoMaxBytes': cap}
        as T;
  }
}

void main() {
  test(
    'portrait policy is refreshed and fails closed for suspended, invalid or unavailable policy',
    () async {
      final transport = _PolicyTransport();
      final client = createSchoolClient(transport);
      expect(await readProfilePhotoLimit(client), 524288);
      transport.cap = 262144;
      expect(await readProfilePhotoLimit(client), 262144);
      expect(transport.reads, 2);
      transport.active = false;
      await expectLater(readProfilePhotoLimit(client), throwsStateError);
      transport.active = true;
      transport.cap = 1;
      await expectLater(readProfilePhotoLimit(client), throwsStateError);
      transport.cap = '524288';
      await expectLater(readProfilePhotoLimit(client), throwsStateError);
      transport.fail = true;
      await expectLater(readProfilePhotoLimit(client), throwsStateError);
    },
  );

  test(
    'upload rechecks a reduced cap before creating an upload intent',
    () async {
      final transport = _PolicyTransport()..cap = 262144;
      await expectLater(
        uploadProfilePhoto(
          client: createSchoolClient(transport),
          schoolId: 'school',
          ownerKind: 'teacher',
          ownerId: 'teacher',
          jpegBytes: Uint8List(300000),
        ),
        throwsException,
      );
      expect(transport.reads, 1);
    },
  );
}
