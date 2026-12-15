import { defineConfig } from 'cf/config'
import { worker } from './tool/worker.mjs'

export default defineConfig(({ mode }) => ({ worker: worker(mode) }))
