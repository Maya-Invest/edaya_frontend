import '../live/pages.dart';
import '../live/press.dart';

void main() => press(setupPages.skip(10).toList(), name: 'setup_b');
