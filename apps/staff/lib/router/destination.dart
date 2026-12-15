import 'package:flutter/material.dart';
import 'package:edaya_staff/common/copy.dart';

enum Destination {
  dashboard(
    '/dashboard',
    'Tableau de bord',
    'Dashboard',
    Icons.dashboard_outlined,
    'WORKSPACE_ACCESS',
  ),
  students(
    '/school/students',
    'Élèves',
    'Students',
    Icons.school_outlined,
    'STUDENT_READ',
  ),
  guardians(
    '/school/guardians',
    'Responsables',
    'Guardians',
    Icons.family_restroom_outlined,
    'PARENT_READ',
  ),
  staff(
    '/school/staff',
    'Personnel',
    'Staff',
    Icons.badge_outlined,
    'STAFF_READ',
  ),
  teachers(
    '/school/teachers',
    'Enseignants',
    'Teachers',
    Icons.co_present_outlined,
    'STAFF_READ',
  );

  const Destination(this.path, this.fr, this.en, this.icon, this.permission);
  final String path, fr, en, permission;
  final IconData icon;
  String title(BuildContext context) => context.t(fr, en);
  String detail(String id) =>
      '$path/${Uri.encodeComponent(id)}${this == guardians ? '' : '/profile'}';
  static Destination? resolve(Uri uri) {
    if (uri.pathSegments
        case ['classes', final group, 'students', ...final rest]
        when group.isNotEmpty &&
            (rest.isEmpty ||
                rest.length == 2 &&
                    rest.first.isNotEmpty &&
                    const {
                      'profile',
                      'enrollments',
                      'incidents',
                      'attendance',
                      'grades',
                      'report-card',
                      'finances',
                      'documents',
                    }.contains(rest.last))) {
      return students;
    }
    if (uri.pathSegments case [
      'school',
      'students',
      final id,
      'enrollments' ||
          'documents' ||
          'incidents' ||
          'attendance' ||
          'grades' ||
          'report-card' ||
          'finances',
    ] when id.isNotEmpty) {
      return students;
    }
    if (uri.pathSegments case [
      'school',
      'teachers',
      final id,
      'assignments' ||
          'availability' ||
          'documents' ||
          'evaluations' ||
          'family-feedback' ||
          'timetable',
    ] when id.isNotEmpty) {
      return teachers;
    }
    if (uri.pathSegments case [
      'school',
      'staff',
      final id,
      'permissions',
    ] when id.isNotEmpty) {
      return staff;
    }
    for (final d in values) {
      if (uri.path == d.path) return d;
      if (d != dashboard &&
          uri.pathSegments.length >= 3 &&
          uri.pathSegments[2].isNotEmpty &&
          d.detail(uri.pathSegments[2]) == uri.path) {
        return d;
      }
    }
    return null;
  }
}
