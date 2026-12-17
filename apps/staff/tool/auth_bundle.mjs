import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

export const replay = process.env.STAFF_ADMISSION_REPLAY === '1'
export const api = replay ? 'http://127.0.0.1:14984' : 'http://127.0.0.1:14985'
const folder = replay ? process.env.STAFF_LIVE_BUILD || 'staff-live' : 'auth'
assert.match(folder, /^[a-z0-9-]+$/)
const build = resolve(import.meta.dir, '../build', folder)
const compiled = 'http://127.0.0.1:14981'
const script = replay ? readFileSync(resolve(build, 'main.dart.js'), 'utf8') : ''
if (replay) assert.ok(script.includes(compiled))

export function serveBundle(route, url) {
  if (replay && url.pathname === '/main.dart.js') {
    return route.fulfill({
      body: script.replaceAll(compiled, api),
      contentType: 'application/javascript',
    })
  }
  const file = resolve(
    build,
    route.request().isNavigationRequest() ? 'index.html' : '.' + url.pathname,
  )
  return file.startsWith(build + '/') ? route.fulfill({ path: file }) : route.abort()
}
