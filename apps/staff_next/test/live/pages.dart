import 'package:edaya_staff_next/app/places.dart';
import 'package:edaya_staff_next/features/tools/tools.dart';

/// Every address of the application, in groups that run side by side.
final dayPages = [
  '/dashboard',
  for (final focus in ['register', 'marks', 'reports']) '/dashboard?focus=$focus',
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
  '/configuration/tools',
  for (final tool in Tool.values) tool.path,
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
