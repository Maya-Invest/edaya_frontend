import { defineConfig } from 'cf/config'
import { worker } from './worker.mjs'

export default defineConfig(({ mode }) => ({ worker: worker(process.env.MOBILE_APP, mode) }))
