/// What time it is on this device. Tests replay a recorded day through [clock].
DateTime now() => clock();
DateTime Function() clock = DateTime.now;
