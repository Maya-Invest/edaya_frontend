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
  qualified.push(...steps.filter(s => ['Validate Guardian PR evidence', 'Validate native PR evidence'].includes(s.name) && s.conclusion === 'success'))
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
const repo = process.env.GITHUB_REPOSITORY || 'Maya-Invest/edaya_frontend'
function fetchApi(path){
  return JSON.parse(execFileSync('gh',['api','repos/'+repo+'/actions/runs/'+path],{encoding:'utf8',maxBuffer:10_000_000}))
}

// Inspect the results inside the composite step. A successful restore step
// alone is not proof of a cache hit. Never print job logs.
export function cacheStats(jobs, log) {
  const rows = jobs.filter(job => job.conclusion === 'success').flatMap(job =>
    job.steps.filter(step => step.conclusion === 'success' && /^Run \.\/\.github\/actions\/(flutter|setup)$/.test(step.name))
      .map(step => ({seconds:duration(step), text:log(job.id)})))
  if (!rows.length) throw Error('No Flutter setup steps found')
  const totals = {sdkHits:0, sdkMisses:0, pubHits:0, pubFallbacks:0, pubMisses:0}
  for (const {text} of rows) {
    const result = text.match(/Flutter SDK cache hit `(true|false)`, Pub cache `(exact|fallback|miss)`/)
    if (result) {
      totals[result[1] === 'true' ? 'sdkHits' : 'sdkMisses']++
      totals[{exact:'pubHits',fallback:'pubFallbacks',miss:'pubMisses'}[result[2]]]++
      continue
    }
    // Historical runs predate the explicit cache report.
    if (/Cache hit for: flutter-(linux|macos)-/i.test(text)) totals.sdkHits++
    else if (/Cache not found for input keys: flutter-(linux|macos)-/i.test(text)) totals.sdkMisses++
    if (/Cache hit for restore-key: flutter-pub-(linux|macos)-/i.test(text)) totals.pubFallbacks++
    else if (/Cache hit for: flutter-pub-(linux|macos)-/i.test(text)) totals.pubHits++
    else if (/Cache not found for input keys: flutter-pub-(linux|macos)-/i.test(text)) totals.pubMisses++
  }
  return {
    setups: rows.length, setupSeconds: sum(rows.map(row => row.seconds)),
    ...totals,
  }
}

function jobLog(id) {
  try {
    return execFileSync('gh', ['api', 'repos/'+repo+'/actions/jobs/'+id+'/logs'],
      {encoding:'utf8',maxBuffer:32_000_000,stdio:'pipe'})
  } catch {
    throw Error('Cannot read job log ' + id)
  }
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
  if (ids[0] === '--cache') {
    if (ids.length < 2) throw Error('Expected one or more run IDs')
    console.table(ids.slice(1).map(id => {
      if (!/^\d+$/.test(id)) throw Error('Invalid run ID')
      const data = fetchApi(id+'/jobs?per_page=100')
      if (data.jobs.length !== data.total_count) throw Error('Incomplete job list for ' + id)
      return {id,...cacheStats(data.jobs,jobLog)}
    }))
    process.exit(0)
  }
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
