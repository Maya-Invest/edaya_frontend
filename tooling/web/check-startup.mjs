import assert from 'node:assert/strict'

// The browser can fetch the bundled fonts while the Flutter app downloads.
// Measure resource order, independent of processor speed and renderer.
export async function checkStartup(page) {
  const { program, fonts } = await page.evaluate(() => {
    const resources = performance.getEntriesByType('resource')
    return {
      program: resources.find(e => /\/main\.dart\.(?:js|wasm)$/.test(e.name))?.responseEnd,
      fonts: resources.filter(e => /\/(?:Inter|Poppins)-.*\.ttf$/.test(e.name))
        .map(e => ({ name: e.name.split('/').at(-1), start: e.startTime })),
    }
  })
  assert(program, 'Missing Flutter application download')
  // Inter Regular also backs Flutter's Roboto alias. With the HTTP cache
  // disabled it can be requested again after the first fetch.
  const early = fonts.filter(font => font.start < program)
  assert.deepEqual(new Set(early.map(font => font.name)), new Set([
    'Inter-Regular.ttf', 'Inter-Medium.ttf', 'Inter-SemiBold.ttf',
    'Inter-Bold.ttf', 'Poppins-SemiBold.ttf',
  ]))
}
