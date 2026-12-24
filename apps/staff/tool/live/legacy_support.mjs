import { resolve } from 'node:path'

// Linked ticket trees may not have a Svelte sibling.
const legacy = process.env.EDAYA_LEGACY_ROOT || resolve(import.meta.dir, '../../../../../edaya_frontend_legacy')
export const legacyWeb = resolve(legacy, 'apps/webapp')
export const legacySupport = name => import(resolve(legacyWeb, 'tests/integration/support', name + '.ts'))
