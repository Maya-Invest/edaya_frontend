import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'prototype_runtime.dart';

bool prototypeIsLive(BuildContext context) {
  try {
    return context.levit.find<PrototypeRuntime>().live;
  } on Object {
    return true;
  }
}
