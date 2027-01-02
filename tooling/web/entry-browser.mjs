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
  const homes = [['guardian', '/login'], ['teacher', '/login'], ['staff', '/'], ['admin', '/']]
  for (const [role, home] of homes)
    assert.equal(await page.locator('#' + role).getAttribute('href'), host(role) + home)
  await page.goto(host('app') + '/unknown?portal=admin')
  await page.reload()
  await page.getByText(/Lien inconnu/).waitFor()
  // Check history before the next navigation. No URL is printed on failure:
  // an old invitation can carry a secret in its path as well as its fragment.
  let checked = 0
  async function follow(role, path, destination = path) {
    const index = ++checked
    try {
      await page.goto(host('app') + path, {waitUntil: 'commit'})
      await page.waitForURL(url => url.href === host(role) + destination, {timeout: 3000})
      assert.equal(await page.evaluate(() => document.referrer), '')
    } catch {
      throw Error('Entry handoff failed for ' + role + ' (case ' + index + ')')
    }
  }

  await follow('staff', '/classes/c1/students/s1/attendance?periodId=t1#week')
  await page.reload()
  await page.goBack()
  await page.getByText(/Lien inconnu/).waitFor({timeout: 3000})
  await page.goForward()
  assert.equal(page.url(), host('staff') + '/classes/c1/students/s1/attendance?periodId=t1#week')
  for (const path of [
    '/dashboard', '/login', '/login/demo', '/onboarding', '/invite', '/support',
    '/account/inbox/n1', '/account/school-ownership', '/account/security',
    '/configuration/tools?task=import&taskTarget=i1&taskStep=preview',
    '/configuration/structure/classes/c1/assignments?q=abc',
    '/school/students/s1/grades?periodId=t1', '/school/marks-review',
    '/finance/billing/f1/history?from=2026-01-01', '/finance/payment?modal=refund&modalTarget=p1',
    '/login?returnTo=%2Fschool%2Fteachers%3Fq%3Dabc', '/login?portal=student',
  ]) await follow('staff', path)
  for (const [role, home] of homes) {
    await follow(role, '/?portal=' + role, home + '?portal=' + role)
    await follow(role, '/login?portal=' + role)
  }
  await follow('staff', '/school/students?portal=admin&b=1&q=abc', '/school/students?q=abc')
  await follow('staff', '/login?portal=https://wrong.test', '/login')
  await follow('staff', '/dashboard/?b=0&b=1', '/dashboard')
  await follow('staff', '/login?panel=signup&method=email-otp&stage=form&lang=fr' +
    '&email=test&code=test&otp=test&verified=1&password=test&error=test&custom=test#access_token=test',
    '/login?panel=signup&method=email-otp&stage=form&lang=fr')
  await follow('teacher', '/?portal=teacher&code=test&refresh_token=test#otp=test',
    '/login?portal=teacher')
  await follow('staff', '/login?returnTo=' + encodeURIComponent('/school/students?q=abc&email=test&b=1#week'),
    '/login?returnTo=' + encodeURIComponent('/school/students?q=abc#week'))
  await follow('staff', '/login?returnTo=' + encodeURIComponent('/dashboard?code=test#token=test'),
    '/login?returnTo=%2Fdashboard')
  await follow('teacher', '/login?portal=teacher&next=' + encodeURIComponent('/calendar?date=2027-01-01&code=test#week'),
    '/login?portal=teacher&next=' + encodeURIComponent('/calendar?date=2027-01-01#week'))
  await follow('teacher', '/?portal=teacher&next=%2F', '/login?portal=teacher')
  await follow('staff', '/login?returnTo=%2F%2Fwrong.test', '/login')
  await follow('staff', '/login?returnTo=%2Finvite%2Fteacher%2Ftest', '/login')
  await follow('staff', '/school/students?photoReview=pending&sortDir=desc&email=test#code=test',
    '/school/students?photoReview=pending&sortDir=desc')
  await follow('staff', '/invite/staff/link#token=synthetic&email=test', '/invite/staff/link#token=synthetic')
  await follow('staff', '/invite/staff/link#token=synthetic&token=other', '/invite/staff/link')
  await follow('staff', '/school/teacher-assignments?teacher=t1&class=c1&q=abc')
  await follow('staff', '/configuration/tools/teacher-assignments?teacher=t1&class=c1&q=abc')
  for (const [kind, role] of [
    ['staff', 'staff'], ['teacher', 'teacher'], ['guardian', 'guardian'],
    ['school-creation', 'staff'], ['school-ownership', 'staff'],
  ]) {
    for (const prefix of ['invite', 'account_linking']) {
      const base = '/' + prefix + '/' + kind + '/'
      await follow(role, base + 'link?b=1&lang=fr&b=0&portal=admin&next=bad#token=synthetic-invitation',
        base + 'link?lang=fr#token=synthetic-invitation')
      await follow(role, base + 'legacy%2Finvitation-value?b=0', base + 'legacy%2Finvitation-value')
    }
  }
  for (const path of ['/invite/teacher/link/extra', '/invite/other/link', '/login/unknown',
      '/account_linking/staff', '/school/unknown', '/?portal=admin&portal=guardian']) {
    await page.goto(host('app') + path)
    await page.getByRole('navigation').waitFor({timeout: 3000})
    assert.equal(await page.getByRole('link').count(), 4)
  }
  console.log(checked, 'Entry handoffs, history, recovery and native associations passed')
} finally {
  await browser.close()
}
