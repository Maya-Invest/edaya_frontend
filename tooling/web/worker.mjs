export const webApps = ['admin', 'staff', 'guardian', 'teacher', 'entry']

export function worker(app, target) {
  if (!webApps.includes(app)) throw Error('Unknown web application')
  if (!['staging', 'production'].includes(target)) throw Error('Explicit deployment mode required')
  // Host assignment is a separate cutover. Never attach a route or public preview here.
  return {
    name: 'edaya-' + target + '-' + (app === 'entry' ? 'app' : app),
    compatibilityDate: '2026-12-08',
    workersDev: false,
    previewUrls: false,
    assets: { notFoundHandling: 'single-page-application' },
  }
}
