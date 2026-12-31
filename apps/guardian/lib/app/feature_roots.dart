/// Where each location belongs. Home is the root; every feature opens from it.
abstract final class FeatureRoots {
  /// Where a child change made on [path] lands: the top of the same feature,
  /// because the open record belongs to the previous child.
  static String rootFor(String path) {
    if (path.startsWith('/session') ||
        path.startsWith('/attendance') ||
        path.startsWith('/calendar')) {
      return '/calendar';
    }
    if (path.startsWith('/scolarite/progress') || path.endsWith('/cahier')) {
      return '/scolarite/progress';
    }
    if (path.startsWith('/scolarite') ||
        path.startsWith('/grade') ||
        path.startsWith('/report-card')) {
      return '/scolarite/notes';
    }
    if (path.startsWith('/fees')) return '/fees';
    if (path.startsWith('/inbox/avis')) return '/inbox/avis';
    if (path.startsWith('/inbox')) return '/inbox';
    if (path == '/child') return path;
    return '/home';
  }

  /// Back from [path] when nothing is underneath, as after a notification.
  static String parentOf(String path) {
    final root = rootFor(path);
    return root == path ? '/home' : root;
  }
}
