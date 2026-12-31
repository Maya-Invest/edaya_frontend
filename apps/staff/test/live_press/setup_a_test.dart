import '../live/pages.dart';
import '../live/press.dart';

void main() => press(setupPages.take(10).toList(), name: 'setup_a');
