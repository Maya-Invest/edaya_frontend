// Test the Cloudflare CLI's actual output, including its exposure settings,
// before recording browser evidence. No request goes to a live domain.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { Miniflare } from 'miniflare'
import { worker } from './worker.mjs'

const { MOBILE_APP: app, TARGET: target } = process.env
const output = resolve('.cloudflare/output/v1/workers/default')
const directory = resolve(output, 'assets')
const config = JSON.parse(readFileSync(resolve(output, 'worker.config.json')))
assert.deepEqual(config, worker(app, target))
console.log('Verified unbound Worker', config.name)

const runtime = new Miniflare({
  cf: false,
  workers: [{
    config: {
      name: config.name, compatibilityDate: config.compatibilityDate,
      assets: { ...config.assets, directory, hasUserWorker: false },
    },
    // Miniflare requires a script. All responses must come from the asset router.
    legacy: { serviceWorkerScript: "addEventListener('fetch', () => { throw Error('Unexpected Worker call') })" },
  }],
})
async function check(path, file = path, type) {
  const navigation = file === '/index.html'
  const response = await runtime.dispatchFetch('https://bundle.test' + path, {
    redirect: 'manual',
    headers: navigation ? { 'Sec-Fetch-Mode': 'navigate', Accept: 'text/html' } : {},
  })
  assert.equal(response.status, 200, path)
  if (type) assert.equal(response.headers.get('content-type')?.split(';')[0], type, path)
  assert.deepEqual(Buffer.from(await response.arrayBuffer()), readFileSync(directory + file), path)
  return response.headers
}
try {
  if (app === 'entry') {
    for (const file of ['assetlinks.json', 'apple-app-site-association']) {
      const path = '/.well-known/' + file
      await check(path, path, 'application/json')
    }
    for (const path of ['/invite/staff/link', '/account_linking/teacher/link']) {
      const headers = await check(path, '/index.html', 'text/html')
      assert.equal(headers.get('referrer-policy'), 'no-referrer')
      assert.equal(headers.get('cache-control'), 'no-store')
    }
  } else {
    await check(app === 'admin' ? '/users' : '/login', '/index.html', 'text/html')
    for (const path of ['/flutter_bootstrap.js', '/main.dart.js', '/assets/FontManifest.json']) await check(path)
    if (app === 'admin') {
      await check('/main.dart.mjs')
      await check('/main.dart.wasm', '/main.dart.wasm', 'application/wasm')
    }
  }
  console.log('Verified HTTP responses for', config.name)
} finally {
  await runtime.dispose()
}
