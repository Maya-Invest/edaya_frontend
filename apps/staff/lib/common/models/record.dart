typedef Json = Map<String, dynamic>;
List<Json> rows(Object? value) => (value as List).cast<Json>();
String name(Json row) =>
    [row['firstName'], row['lastName']].whereType<String>().join(' ').trim();

String? lifeCycle(Json row) =>
    row['status'] ??
    switch (row['isActive']) {
      true => 'active',
      false => 'inactive',
      _ => null,
    };
