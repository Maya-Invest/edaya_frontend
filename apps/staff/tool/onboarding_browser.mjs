// Use the sibling Svelte test fixture against the disposable Rust backend.
// EDAYA_TEST_OTP_FILE must point at that fixture's private local mailbox.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'
import { staffButton } from './browser_controls.mjs'
import { legacySupport } from './live/legacy_support.mjs'
const { requestSchoolCreationInvitation } = await legacySupport('api-provision')
import { api, replay, serveBundle } from './auth_bundle.mjs'

const origin = 'http://127.0.0.1:14177'
const output = resolve(import.meta.dir, '../../../.ci-evidence/staff/R130')
mkdirSync(output, { recursive: true })
process.env.API_URL = api
process.env.EDAYA_FIXTURE_PLATFORM_EMAIL = 'fixture-admin@edaya.test'
const email = 'setup-' + Date.now() + '@edaya.test'
const {token} = await requestSchoolCreationInvitation(api,origin,email)
const browser = await chromium.launch()
const page = await browser.newPage({viewport:{width:1280,height:1080},serviceWorkers:'block'})
page.setDefaultTimeout(14000)
const errors = []
let claims = 0
const attempts = []
let drop = true
const editRetry = process.argv.includes('--edit-retry')
const pause = () => page.waitForTimeout(480)
const shot = async name => {
  await pause()
  await page.screenshot({path:resolve(output,'flutter-'+name+'.png')})
}
try {
  page.on('pageerror', error=>errors.push(error.name))
  page.on('console', msg=>{
    if (/EXCEPTION|overflowed/.test(msg.text())) errors.push('Flutter rendering error')
  })
  await page.addInitScript(()=>localStorage.setItem('edaya-staff-language','en'))
  await page.route('**/*', async route=>{
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === api) {
      if(request.method()==='POST' && url.pathname.includes('invitation-claims/complete')) claims++
      if(request.method()==='POST' && url.pathname.endsWith('/provision')){
        const data = request.postDataJSON()
        attempts.push([data.schoolId,data.requestId])
        if(drop){
          const response = await route.fetch()
          console.log('provision',response.status())
          if (!response.ok()) return route.fulfill({response})
          drop = false
          return route.abort()
        }
      }
      return route.continue()
    }
    if(url.origin!==origin) return route.abort()
    return serveBundle(route, url)
  })
  const button = name => staffButton(page, name)
  const text = pattern=>page.getByText(pattern).or(page.getByLabel(pattern)).first()
  const write = async (field,value)=>{
    await field.click()
    await page.waitForTimeout(300)
    await page.keyboard.insertText(value)
  }
  await page.goto(origin+'/login?panel=signup')
  await button('Sign in').waitFor()
  await write(page.getByRole('textbox').first(),email)
  await button('Send code').click()
  const code = page.waitForResponse(r=>r.url().endsWith('/testing/otp')&&r.ok())
  await button('Enter test code').click()
  await code
  await pause()
  await button('Verify and continue').click()
  await button('Create account').click()
  await text(/Invitation required/).waitFor()
  await shot('invitation-required')
  await page.goto(origin+'/')
  await text(/Invitation required/).waitFor()
  const prefix = replay ? '/account_linking' : '/invite'
  const hint = replay ? '?b=0&b=1' : ''
  await page.goto(origin + prefix + '/school-creation/link' + hint + '#token=' + encodeURIComponent(token))
  await page.waitForURL(url => url.pathname === '/invite/school-creation/link' && !url.searchParams.has('b'))
  await button('Accept invitation').click()
  await page.waitForURL(/onboarding\?step=1$/)
  await page.goto(origin+'/onboarding?step=4')
  await page.waitForURL(/onboarding\?step=1$/)
  const field = name=>page.getByRole('textbox',{name}).first()
  await field(/School name/).waitFor()
  await shot('school')
  await button('Continue').click()
  await text(/Required/).waitFor()
  await shot('school-validation')
  // Move focus away from the validation error before making edits.
  await field(/City/).click()
  await pause()
  await write(field(/Currency/),'XOF')
  await pause()
  await write(field(/City/),'Abidjan')
  await pause()
  await write(field(/School name/),'Ecole de la Lagune')
  await pause()
  const saved = () => page.evaluate(()=>{
    const key = Object.keys(localStorage).find(k=>k.startsWith('edaya:onboarding:draft:'))
    const {school} = JSON.parse(localStorage.getItem(key))
    return [school.name,school.city,school.financeCurrency]
  })
  assert.deepEqual(await saved(), ['Ecole de la Lagune','Abidjan','XOF'])
  await text(/^Semesters$/).click()
  await shot('semesters')
  await text(/^Trimesters$/).click()
  await pause()
  await page.reload()
  await field(/School name/).waitFor()
  await page.setViewportSize({width:360,height:840})
  await shot('school-small')
  assert.deepEqual(await saved(), ['Ecole de la Lagune','Abidjan','XOF'])
  await page.setViewportSize({width:1280,height:1080})
  await pause()
  await button('Continue').click()
  await page.waitForURL(/step=2$/)
  console.log('School and reload passed')
  await page.getByRole('checkbox').first().click()
  await text(/Add a class/).click()
  await shot('structure')
  await button('Continue').click()
  await page.waitForURL(/step=3$/)
  await shot('staff')
  await button('Account security').click()
  await page.waitForURL(/account\/security.*step=3/)
  await button('Close').click()
  await page.waitForURL(/onboarding\?step=3/)
  await button('Add colleague').waitFor()
  await button('Add colleague').click()
  await write(field(/Email/),'invalid')
  await button('Continue').click()
  await text(/Enter a valid email/).waitFor()
  await shot('invalid-staff')
  await text(/Remove colleague 1/).click()
  await button('Skip this step').click()
  await page.waitForURL(/step=4$/)
  await shot('review')
  await text(/Sixième/).click()
  await text(/chapters/).click()
  await text(/Weight/).waitFor()
  await shot('chapters')
  await text(/Sixième/).click()
  await button('Language EN').click()
  await page.getByRole('menuitemcheckbox',{name:'Français'}).click()
  await page.emulateMedia({reducedMotion:'reduce',colorScheme:'dark'})
  await page.setViewportSize({width:320,height:840})
  await shot('review-fr-dark')
  await page.setViewportSize({width:1280,height:1080})
  await page.emulateMedia({reducedMotion:'no-preference',colorScheme:'light'})
  await page.reload()
  await button('Confirm setup').waitFor()
  await button('Confirm setup').click()
  await text(/Save unconfirmed/).waitFor()
  await shot('retry')
  if (editRetry) {
    await button('Edit Team').click()
    await page.waitForURL(/step=3$/)
    await write(field(/Your staff ID/),'LATE-EDIT')
    await button('Skip this step').click()
    await page.waitForURL(/step=4$/)
    await text(/LATE-EDIT/).waitFor()
  }
  await button('Confirm setup').click()
  await button('Open dashboard').waitFor()
  await shot('success')
  if (editRetry) assert.equal(await text(/LATE-EDIT/).count(),0)
  await page.reload()
  await button('Open dashboard').waitFor()
  await button('Open dashboard').click()
  await page.waitForURL(/dashboard$/)
  await page.reload()
  await page.waitForURL(/dashboard$/)
  await button('Students').waitFor()
  assert.equal(attempts.length,editRetry ? 1 : 2)
  if (!editRetry) assert.deepEqual(attempts[0],attempts[1])
  assert.equal(claims,1)
  assert.deepEqual(errors,[])
  console.log('Registration, admission, setup, replay and dashboard passed')
} catch (error) {
  console.log('Stopped at', new URL(page.url()).pathname.split('/')[1], errors)
  await shot('failure')
  throw error
} finally {
  await browser.close()
}
