import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'

const { WEB_BUILD: build, TARGET: target } = process.env
assert(['staging', 'production'].includes(target))
const host = role => 'https://' + (target === 'staging' ? 'staging.' : '') + role + '.edayaplus.com'
const file = name => readFileSync(resolve(build, name), 'utf8')
const android = JSON.parse(file('.well-known/assetlinks.json'))
const ios = JSON.parse(file('.well-known/apple-app-site-association')).applinks.details
const headers = file('_headers').split('\n\n')
for (const name of ['assetlinks.json', 'apple-app-site-association']) {
  assert(headers.some(rule => rule.startsWith('/.well-known/' + name + '\n  Content-Type: application/json\n')))
}
for (const role of ['guardian', 'teacher']) {
  const asset = android.find(row => row.target.package_name === 'ca.mayainvest.edaya.' + role)
  assert(asset.relation.includes('delegate_permission/common.handle_all_urls'))
  assert(asset.target.sha256_cert_fingerprints.length > 0)
  const detail = ios.find(row => row.appIDs.includes('SQFU4GGCX2.ca.maya-invest.edaya.' + role))
  for (const prefix of ['invite', 'account_linking']) {
    assert(detail.components.some(item => item['/'] === '/' + prefix + '/' + role + '/*'))
    assert(headers.some(rule => rule.startsWith('/' + prefix + '/*\n') &&
      rule.includes('Referrer-Policy: no-referrer') && rule.includes('Cache-Control: no-store')))
  }
}
const browser = await chromium.launch()
try {
  const page = await browser.newPage({ serviceWorkers: 'block' })
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin !== host('app')) return route.fulfill({ contentType: 'text/html', body: 'destination' })
    const path = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
    return path.startsWith(build + '/') ? route.fulfill({ path }) : route.abort()
  })
  await page.goto(host('app'))
  for (const role of ['guardian', 'teacher', 'staff', 'admin'])
    assert.equal(await page.locator('#' + role).getAttribute('href'), host(role) + '/')
  await page.goto(host('app') + '/unknown?portal=admin')
  await page.reload()
  await page.getByText(/Lien inconnu/).waitFor()
  const links = [
    ['staff', '/dashboard'], ['staff', '/login?portal=https://wrong.test'], ['staff', '/onboarding'],
    ['guardian', '/login?portal=guardian'], ['teacher', '/login?portal=teacher'],
    ['staff', '/account_linking/school-ownership/link?b=0&b=1#token=synthetic-invitation'],
    ['staff', '/invite/school-creation/link?b=1#token=synthetic-invitation'], ['staff', '/invite/school-ownership/link#token=synthetic-invitation'],
  ]
  for (const role of ['staff', 'teacher', 'guardian'])
    for (const prefix of ['invite', 'account_linking'])
      links.push([role, '/' + prefix + '/' + role + '/link?b=1&lang=fr#token=synthetic-invitation'])
  for (const [role, path] of links) {
    await page.goto(host('app') + path, {waitUntil: 'commit'})
    const expected = new URL(path, host(role))
    if (expected.searchParams.has('b')) expected.searchParams.delete('b')
    await page.waitForURL(expected.href, { timeout: 5000 })
    assert.equal(await page.evaluate(() => document.referrer), '')
  }
  console.log('Entry role links, recovery and native associations passed')
} finally {
  await browser.close()
}
