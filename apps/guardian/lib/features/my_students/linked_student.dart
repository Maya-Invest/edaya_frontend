class LinkedStudent {
  const LinkedStudent({
    required this.id,
    required this.firstName,
    required this.lastName,

    this.schoolId = '',

    this.photoUrl,
  });

  factory LinkedStudent.fromJson(Map<String, dynamic> json) {
    return LinkedStudent(
      id: json['id'] as String,
      firstName: json['firstName'] as String,
      lastName: json['lastName'] as String,

      schoolId: json['schoolId'] as String? ?? '',

      photoUrl: json['photoUrl'] as String?,
    );
  }

  final String id;
  final String firstName;
  final String lastName;

  final String schoolId;

  final String? photoUrl;

  String get fullName => '$firstName $lastName';

  String get initials {
    final first = firstName.trim().isNotEmpty ? firstName.trim()[0] : '';
    final last = lastName.trim().isNotEmpty ? lastName.trim()[0] : '';
    return '$first$last'.toUpperCase();
  }
}
