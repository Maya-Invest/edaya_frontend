typedef EntityQuery = Map<String, dynamic>;

EntityQuery entitiesByIds(List<String> ids) {
  if (ids.isEmpty) {
    return {
      'id': {
        '\$in': ['__no_match__'],
      },
    };
  }

  return {
    'id': {'\$in': ids},
  };
}

EntityQuery classGroupScope(String classGroupId) {
  return {'classGroupId': classGroupId};
}

EntityQuery academicYearScope(String academicYearId) {
  return {'academicYearId': academicYearId};
}

EntityQuery recordsForField(String field, List<String> ids) {
  if (ids.isEmpty) {
    return {
      field: {
        '\$in': ['__no_match__'],
      },
    };
  }
  return {
    field: {'\$in': ids},
  };
}

EntityQuery recordsForFieldIds(String field, List<String> ids) {
  return recordsForField(field, ids);
}

EntityQuery progressForLessonSessions(List<String> lessonSessionIds) {
  return recordsForFieldIds('lessonSessionId', lessonSessionIds);
}

/// A lesson's attendance records belong to its `lesson:<lessonSessionId>` sheet.
EntityQuery attendanceForLesson(String lessonSessionId) =>
    recordsForFieldIds('sheetId', ['lesson:$lessonSessionId']);
