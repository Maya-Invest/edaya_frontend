// Ordered GitHub paths. The same list feeds push and pull_request.
const preparation = ['_shared', '_gate', '_prepare']
const checks = ['_fingerprint', '_prepare_rust', '_check', '_integration']
const delivery = ['_qualify_app', '_report']
const workflows = names => names.map(name => '.github/workflows/' + name + '.yml')

export function paths(app) {
  const shared = [
    'packages/**', 'branding/**', 'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
    '.github/workflows/' + app + '-*.yml', ...workflows(preparation),
  ]
  if (app === 'common') return [
    ...shared, 'tooling/**', 'android-signing/**', '.github/actionlint.yaml',
    '.github/ci/**', '.github/scripts/**', '.github/actions/**',
    ...workflows([...checks, '_common', '_qualify_check']),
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
    '.github/scripts/gate.mjs', '.github/actions/checks/staff/**', '!apps/staff/tracker/**',
    '!tooling/repo/lib/src/rust_worker.dart',
    '!**/*.md', '!**/docs/**',
  ]

  return [
    ...inputs, 'tooling/integration_tests/**', '!tooling/integration_tests/test/**',
    'tooling/flutter_integration/**', '.github/actions/**', '.github/scripts/**',
    '!.github/scripts/*.test.mjs', ...workflows([...checks, ...delivery]),
    ...(native ? [
      'tooling/apple/**', '!tooling/apple/test/**', 'android-signing/**',
      ...workflows(['_build_android', '_build_ios', '_reserve_store_build',
        '_publish_play', '_upload_testflight', '_submit_app_review']),
    ] : [
      '!tooling/flutter_integration/levit_fixtures.dart', '!.github/scripts/reserve-store-build.sh',
      '!.github/actions/upload-ios/**', '!.github/actions/store-identity/**',
      ...workflows(['_build_web', '_test_web_release', '_deploy_cloudflare']),
    ]),
    '!.github/actions/checks/staff/**', '!**/*.md', '!**/docs/**',
  ]
}
