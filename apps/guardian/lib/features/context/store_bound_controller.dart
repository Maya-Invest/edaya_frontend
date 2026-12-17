import 'package:levit_flutter/levit_flutter.dart';

import '../../mock/mock_store.dart';

class StoreBoundController extends LevitController {
  StoreBoundController(this.store);

  final MockStore store;
  LxReadable<int> get storeTick => store.revision;
}
