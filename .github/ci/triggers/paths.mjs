export function paths(app, workflows) {
  const shared = [
    'packages/**', 'branding/**', 'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
    '.github/workflows/' + app + '-*.yml', ...workflows,
  ]
  if (app === 'common') return [
    ...shared, 'tooling/**', 'android-signing/**', '.github/actionlint.yaml',
    '.github/ci/**', '.github/scripts/**', '.github/actions/**', '.github/workflows/cache-warm.yml',
    '!**/*.md', '!**/docs/**',
  ]

  const native = app === 'guardian' || app === 'teacher'
  const inputs = [
    'apps/' + app + '/**', ...shared,
    '!packages/*/test/**', 'tooling/repo/**', '!tooling/repo/test/**',
    ...(native ? ['!packages/edaya_web_design/**'] : [
      'external_packages/Syncfusion/**', '!tooling/repo/lib/src/android.dart',
      '!tooling/repo/lib/src/play.dart',
    ]),
  ]
  if (app === 'staff') return [
    ...inputs, '.github/actions/flutter/**', '.github/actions/setup/**',
    '.github/scripts/gate.mjs', '.github/actions/checks/staff/**', '.github/actions/checks/chromium/**', '!apps/staff/tracker/**',
    '!tooling/repo/lib/src/rust_worker.dart',
    '!**/*.md', '!**/docs/**',
  ]

  return [
    ...inputs, 'tooling/integration_tests/**', '!tooling/integration_tests/test/**',
    'tooling/flutter_integration/**', '.github/actions/**', '.github/scripts/**',
    '!.github/scripts/*.test.mjs', '!.github/scripts/timings.mjs',
    ...(native ? [
      'tooling/apple/**', '!tooling/apple/test/**', 'android-signing/**',
    ] : [
      '!tooling/flutter_integration/levit_fixtures.dart', '!.github/scripts/reserve-store-build.sh',
      '!.github/actions/upload-ios/**', '!.github/actions/store-identity/**',
    ]),
    '!.github/actions/checks/staff/**', '!**/*.md', '!**/docs/**',
  ]
}
