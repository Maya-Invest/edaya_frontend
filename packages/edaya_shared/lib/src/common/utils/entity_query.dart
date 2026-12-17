typedef EntityQuery = Map<String, dynamic>;

/// Matches school API `MAX_LIST_LIMIT`. Use whenever a family/teacher catalog
/// load can exceed the API default of 50 rows.
const catalogListPageSize = 500;

EntityQuery catalogQuery(EntityQuery query) {
  return {...query, r'$limit': catalogListPageSize};
}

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

EntityQuery studentScope(String studentId) {
  return {'studentId': studentId};
}

EntityQuery academicYearScope(String academicYearId) {
  return {'academicYearId': academicYearId};
}

EntityQuery sessionScope(String sessionId) {
  return {'sessionId': sessionId};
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

EntityQuery assignmentsForLessonSessions(List<String> lessonSessionIds) {
  return recordsForFieldIds('lessonSessionId', lessonSessionIds);
}

EntityQuery assignmentsForAssessments(List<String> assessmentIds) {
  return recordsForFieldIds('assessmentId', assessmentIds);
}

EntityQuery assignmentsForClassSubjects(List<String> classSubjectIds) {
  return recordsForFieldIds('classSubjectId', classSubjectIds);
}

EntityQuery progressForLessonSessions(List<String> lessonSessionIds) {
  return recordsForFieldIds('lessonSessionId', lessonSessionIds);
}

/// A lesson's attendance records belong to its `lesson:<lessonSessionId>` sheet.
EntityQuery attendanceForLesson(String lessonSessionId) =>
    recordsForFieldIds('sheetId', ['lesson:$lessonSessionId']);
