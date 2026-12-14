// Read-only comparison of completed GitHub Actions runs. Pass equivalent runs
// on each side of "--". Keep full, incremental and warm/cold runs separate.
import { execFileSync } from 'node:child_process'
import { pathToFileURL } from 'node:url'

const time = value => Date.parse(value) / 1000
const duration = row => time(row.completed_at) - time(row.started_at)
const sum = items => items.reduce((n, value) => n + value, 0)
export function measure(run, jobs) {
  if (run.conclusion !== 'success' || jobs.some(j => !['success','skipped'].includes(j.conclusion)))
    throw Error('Use successful runs for timing comparisons')
  const active = jobs.filter(j => j.conclusion === 'success')
  const steps = active.flatMap(j => j.steps || [])
  const qualified = active.filter(j => /Full validation|qualify_(admin|guardian|teacher)|qualification \/ qualification/i.test(j.name))
  const publishing = active.filter(j => /TestFlight|App Review|Google Play|publish_(android|ios|web)(_| |$)/i.test(j.name))
  const start = time(run.created_at)
  const end = time(run.updated_at)
  if (!qualified.length) throw Error('No qualification timestamps for ' + run.id)
  const setup = steps.filter(s => s.conclusion === 'success' && /setup|set up job|checkout|restore|download-artifact|actions\/flutter/i.test(s.name))
  const cache = steps.filter(s => /cache|seed Flutter|seed Pub/i.test(s.name))
  return {
    total: end - start,
    qualification: Math.max(...qualified.map(timeRow => time(timeRow.completed_at))) - start,
    runner: sum(active.map(duration)),
    macOS: sum(active.filter(j => j.labels.some(label => label.startsWith('macos'))).map(duration)),
    setup: sum(setup.map(duration)),
    publication: sum(publishing.map(duration)),
    cacheStepsRun: cache.filter(s => s.conclusion === 'success').length,
    cacheStepsSkipped: cache.filter(s => s.conclusion === 'skipped').length,
  }
}
function fetchApi(path){
  const repo = process.env.GITHUB_REPOSITORY || 'Maya-Invest/edaya_mobile'
  return JSON.parse(execFileSync('gh',['api','repos/'+repo+'/actions/runs/'+path],{encoding:'utf8',maxBuffer:10_000_000}))
}
export function summarize(rows) {
  if (rows.length < 5) throw Error('Supply at least five comparable completed runs per group')
  return Object.fromEntries(Object.keys(rows[0]).map(key=>{
    const sorted = rows.map(row=>row[key]).sort((a,b)=>a-b)
    if(!sorted.every(Number.isFinite)) throw Error('Incomplete timing data')
    return [key,{median:(sorted[Math.floor((rows.length-1)/2)]+sorted[Math.floor(rows.length/2)])/2,p95:sorted[Math.ceil(rows.length*.95)-1]}]
  }))
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const ids = process.argv.slice(2)
  const split = ids.indexOf('--')
  if(split < 5 || ids.length-split < 6 || new Set(ids).size !== ids.length) throw Error('Expected five distinct baseline and candidate run IDs separated by --')
  for (const [name, group] of [['baseline',ids.slice(0,split)],['candidate',ids.slice(split+1)]]) {
    const rows = group.map(id=>{
      if(!/^\d+$/.test(id)) throw Error('Invalid run ID')
      const run=fetchApi(id)
      const data=fetchApi(id+'/jobs?per_page=100')
      if(data.jobs.length!==data.total_count || run.run_attempt!==1) throw Error('Incomplete or retried run '+id)
      return measure(run,data.jobs)
    })
    console.log(name, 'seconds and cache step counts')
    console.table(summarize(rows))
  }
}
