/// Flutter Web 3.44 decodes the entire route before passing it to UrlStrategy.
/// Restore the router's encoded path and query only for that exact update.
/// Initial addresses, history traversals and unrelated routes pass through.
String historyAddress(String reported, Uri? current) {
  if (current == null ||
      current.hasAuthority ||
      current.hasScheme ||
      !current.path.startsWith('/') ||
      reported == current.toString()) {
    return reported;
  }
  final encoded = Uri(
    path: current.path,
    queryParameters: current.queryParametersAll.isEmpty
        ? null
        : current.queryParametersAll,
    fragment: current.fragment.isEmpty ? null : current.fragment,
  );
  return Uri.decodeComponent(encoded.toString()) == reported
      ? current.toString()
      : reported;
}
