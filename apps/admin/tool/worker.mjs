export function worker(target) {
  if (!['staging', 'production'].includes(target)) throw Error('Explicit Admin deployment mode required')
  const staging = target === 'staging'
  return {
    name: staging ? 'edaya-webadmin-dart-staging' : 'edaya-webadmin-dart',
    domains: [staging ? 'staging.admin-dart.edayaplus.com' : 'admin-dart.edayaplus.com'],
    compatibilityDate: '2026-12-01',
    workersDev: false,
    previewUrls: false,
    assets: { notFoundHandling: 'single-page-application' },
  }
}
