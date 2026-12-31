import 'package:edaya_staff_next/app/places.dart';

/// Every address of the application, in groups that run side by side.
final dayPages = [
  '/dashboard',
  for (final focus in ['register', 'marks', 'reports', 'teachers']) '/dashboard?focus=$focus',
  '/account',
  '/account/notifications',
  '/account/inbox',
  '/classes',
  '/school/excuses',
  '/school/events',
  '/school/corrections',
  '/school/messages',
  '/school/announcements',
  '/school/family-feedback',
  '/school/calendar',
];

final classPages = [for (final tab in ClassTab.values) '/classes/ci-6a/${tab.path}'];

final peoplePages = [
  '/school/students',
  '/school/guardians',
  '/school/teachers',
  '/school/staff',
  '/finance/billing',
  '/finance/payment',
  '/finance/fees',
];

final setupPages = [
  '/configuration',
  for (final setup in Setup.values) setup.path,
  Place.imports.path,
  '${Place.imports.path}?kind=students',
  '${Place.imports.path}?view=history',
  Place.planner.path,
  for (final step in ['dates', 'rules', 'review']) '${Place.planner.path}?step=$step',
  '/finance/checks',
];

final everyPage = [...dayPages, ...classPages, ...peoplePages, ...setupPages];

/// Forms and states the offline tests open besides.
final extraPages = [
  '/school/students?do=new',
  '/school/students?q=aka',
  '/finance/payment?do=new',
  '/classes/ci-5a/students',
  '/classes/ci-5a/evaluations',
];
