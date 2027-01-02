// The runtime gate imports the same rules. The pipeline test compares them
// with Pub's transitive graph. Leave unknown packages in every Flutter filter.
const flutter = ['admin', 'guardian', 'teacher', 'staff']
export const packageConsumers = new Map([
  ['edaya_workbench', ['admin', 'staff']],
  ['edaya_shared', ['guardian', 'teacher', 'staff']],
  ['edaya_auth', [...flutter, 'api']],
  ['edaya_api_client', [...flutter, 'api']],
])
export const entryAssets = [
  'packages/edaya_shared/assets/brand/edaya-horizontal-couleur.png',
  ...['Inter-Regular.ttf', 'Poppins-SemiBold.ttf', 'Inter-OFL.txt', 'Poppins-OFL.txt']
    .map(file => 'packages/edaya_shared/lib/fonts/' + file),
]

export function paths(app, workflows) {
  const shared = [
    'packages/**', 'branding/**', 'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml',
    '.github/workflows/' + app + '-*.yml', ...workflows,
  ]
  if (app === 'common') return [
    ...shared, 'apps/*/pubspec.yaml', 'tooling/**', 'android-signing/**', '.github/actionlint.yaml',
    '.github/ci/**', '.github/scripts/**', '.github/actions/**', '.github/workflows/cache-warm.yml',
    '!**/*.md', '!**/docs/**',
  ]

  if (app === 'entry') return [
    'apps/entry/**', 'tooling/web/**', ...entryAssets,
    '.github/workflows/entry-*.yml', ...workflows,
    '.github/actions/checks/chromium/**', '.github/scripts/gate.mjs', '.github/scripts/release*', '.github/scripts/publication.mjs',
    '.github/scripts/report.mjs', 'tooling/repo/bin/workflow.dart', 'tooling/repo/lib/src/execution.dart',
    'tooling/repo/lib/src/pipeline.dart', '!**/*.md', '!**/docs/**',
  ]
  const native = app === 'guardian' || app === 'teacher'
  const inputs = [
    'apps/' + app + '/**', ...shared, 'tooling/web/**',
    ...(!native ? ['.github/workflows/staging-web.yml', '.github/scripts/staging-web.mjs'] : []),
    ...[...packageConsumers].filter(([, consumers]) => !consumers.includes(app))
      .map(([name]) => '!packages/' + name + '/**'),
    '!packages/*/test/**', 'tooling/repo/**', '!tooling/repo/test/**',
    ...(native ? [] : [
      '!tooling/repo/lib/src/android.dart',
      '!tooling/repo/lib/src/play.dart',
    ]),
  ]
  if (app === 'staff') return [
    ...inputs, '.github/actions/flutter/**', '.github/actions/setup/**',
    '.github/scripts/gate.mjs', '.github/scripts/release*', '.github/scripts/publication.mjs', '.github/scripts/report.mjs',
    '.github/actions/restore-publication/**', '.github/actions/stage/**', '.github/actions/checks/staff/**', '.github/actions/checks/chromium/**',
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
