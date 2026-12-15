const detailsPath = '/configuration/structure/details';

/// Legacy paths map to the new details tab. Keep repeated query parameters.
Uri? gradeLevelRedirect(Uri uri) {
  final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty || parts.first != 'configuration') return null;
  if (parts.length == 1) return Uri(path: detailsPath);
  if (parts[1] == 'structure' && parts.length == 2) {
    return uri.replace(path: detailsPath);
  }
  if (parts[1] != 'grade-levels') return null;
  final fields = Map<String, dynamic>.of(uri.queryParametersAll);
  if (parts.length > 2) fields['gradeLevel'] = parts[2];
  const aliases = {
    'create': 'create-level',
    'edit': 'edit-level',
    'delete': 'delete-level',
    'grading': 'level-grading',
  };
  final alias = aliases[uri.queryParameters['modal']];
  if (alias != null) fields['modal'] = alias;
  return fields.isEmpty
      ? Uri(path: detailsPath)
      : uri.replace(path: detailsPath, queryParameters: fields);
}

enum StructureTab {
  details,
  subjects,
  classes;

  String get path => '/configuration/structure/$name';
}

Uri structureAddress(Uri uri, String id, StructureTab tab) {
  final fields = Map<String, dynamic>.of(uri.queryParametersAll)
    ..removeWhere(
      (key, _) => const {
        'q',
        'modal',
        'modalTarget',
        'modalStep',
        'modalTab',
        'tab',
        'cycle',
      }.contains(key),
    )
    ..['gradeLevel'] = id;
  return uri.replace(path: tab.path, queryParameters: fields);
}
