import 'package:edaya_staff/common/models/record.dart';

class DatasetChoice {
  const DatasetChoice({
    required this.id,
    required this.version,
    required this.countryCode,
    required this.label,
    required this.isDefault,
  });

  factory DatasetChoice.fromJson(Json json) => DatasetChoice(
    id: json['id'],
    version: json['version'],
    countryCode: json['countryCode'],
    label: json['label'],
    isDefault: json['isDefault'],
  );

  final String id, version, countryCode, label;
  final bool isDefault;

  Json toJson() => {
    'id': id,
    'version': version,
    'countryCode': countryCode,
    'label': label,
    'isDefault': isDefault,
  };
}

class DatasetCatalog {
  const DatasetCatalog({
    required this.id,
    required this.version,
    required this.templates,
  });

  factory DatasetCatalog.fromJson(Json json) {
    Map<String, String> names(String key) => {
      for (final row in rows(json[key])) row['code']: row['name'],
    };
    final disciplines = names('disciplines');
    final categories = names('subjectCategories');
    final scales = {
      for (final scale in rows(json['gradeScales'] ?? const []))
        scale['code']: scale,
    };
    DatasetSubject subject(Json item, Map<String, String> modules) =>
        DatasetSubject(
          name: item['name'],
          shortName: item['shortName'] ?? item['code'],
          moduleName: modules[item['reportModuleCode']] ?? '',
          reportOrder: item['reportOrder'] ?? 0,
          code: item['code'],
          coefficient: item['coefficient'],
          isOptional: item['isOptional'],
          disciplineName:
              disciplines[item['disciplineCode']] ?? item['disciplineCode'],
          categoryName:
              categories[item['categoryCode']] ?? item['categoryCode'],
          matters: [for (final row in _ordered(item['chapters'])) row['title']],
        );
    DatasetLevel level(Json item) {
      final modules = <String, String>{
        for (final module in _ordered(item['reportModules'] ?? const []))
          module['code']: module['name'],
      };
      final Json? policy = item['gradingPolicy'];
      final scale = scales[policy?['gradeScaleCode']];
      return DatasetLevel(
        id: item['id'],
        name: item['name'],
        shortLabel: item['shortLabel'],
        subjects: [
          for (final row in rows(item['subjects'])) subject(row, modules),
        ],
        moduleNames: modules.values.toList(),
        grading: policy == null || scale == null
            ? null
            : DatasetGrading.fromJson(policy, scale),
      );
    }

    return DatasetCatalog(
      id: json['id'],
      version: json['version'],
      templates: [
        for (final item in rows(json['templates']))
          DatasetTemplate(
            id: item['id'],
            label: item['label'],
            description: item['description'],
            gradeLevels: _ordered(item['gradeLevels']).map(level).toList(),
          ),
      ],
    );
  }

  final String id, version;
  final List<DatasetTemplate> templates;
}

List<Json> _ordered(Object? items) =>
    rows(items).toList()
      ..sort((a, b) => (a['order'] as num).compareTo(b['order']));

class DatasetTemplate {
  const DatasetTemplate({
    required this.id,
    required this.label,
    required this.description,
    required this.gradeLevels,
  });
  final String id, label, description;
  final List<DatasetLevel> gradeLevels;
}

class DatasetLevel {
  const DatasetLevel({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.subjects,
    this.moduleNames = const [],
    this.grading,
  });
  final String id, name, shortLabel;
  final List<DatasetSubject> subjects;
  final List<String> moduleNames;
  final DatasetGrading? grading;

  Map<String, List<DatasetSubject>> get modules {
    final result = {for (final name in moduleNames) name: <DatasetSubject>[]};
    for (final subject in subjects) {
      (result[subject.moduleName] ??= []).add(subject);
    }
    for (final group in result.values) {
      group.sort((a, b) => a.reportOrder.compareTo(b.reportOrder));
    }
    return result;
  }

  /// Rust uses A through J, then switches to the one-based number.
  String className(int index, String classNamingMode) {
    final suffix = classNamingMode == 'alphabetical' && index >= 0 && index < 10
        ? 'ABCDEFGHIJ'[index]
        : (index + 1).toString();
    return '$shortLabel $suffix';
  }
}

class DatasetSubject {
  const DatasetSubject({
    required this.name,
    required this.code,
    required this.disciplineName,
    required this.categoryName,
    required this.matters,
    required this.coefficient,
    required this.isOptional,
    this.shortName = '',
    this.moduleName = '',
    this.reportOrder = 0,
  });
  final String name, code, disciplineName, categoryName;
  final String shortName, moduleName;
  final int reportOrder;
  final List<String> matters;
  final num coefficient;
  final bool isOptional;
}

class DatasetGrading {
  const DatasetGrading({
    required this.name,
    required this.passThreshold,
    required this.ranges,
  });

  factory DatasetGrading.fromJson(Json policy, Json scale) {
    final ranges = rows(scale['ranges']);
    return DatasetGrading(
      name: scale['name'],
      passThreshold: policy['passThreshold'],
      ranges: [
        for (final (index, range) in ranges.indexed)
          GradeRange(
            minScore: range['minScore'],
            maxScore: range['maxScore'],
            label: range['label'],
            inclusiveMax: index == ranges.length - 1,
          ),
      ],
    );
  }

  final String name;
  final num passThreshold;
  final List<GradeRange> ranges;
}

class GradeRange {
  const GradeRange({
    required this.minScore,
    required this.maxScore,
    required this.label,
    required this.inclusiveMax,
  });
  final num minScore, maxScore;
  final String label;
  final bool inclusiveMax;
}
