import { test, expect } from 'bun:test'
import { inventory, trackTask } from './levit-inventory'

const tree = {
  roots: [{ id: 1, dependencies: [{ key: 'Page' }], children: [] }],
}
const source = {
  ownerId: '1:Page',
  cleanupOwnerId: '1:Page',
  scopeId: 1,
  listenerCount: 1,
}
const graph = { variables: [source] }
test('live owner must have an actual cleanup registration', () => {
  expect(() => inventory(tree, graph)).not.toThrow()
  for (const change of [
    { scopeId: 99 },
    { ownerId: '?' },
    { cleanupOwnerId: null },
  ]) {
    expect(() =>
      inventory(tree, { variables: [{ ...source, ...change }] }),
    ).toThrow()
  }
})
test('a deliberately retained listener changes the baseline', () => {
  const leak = { variables: [{ ...source, listenerCount: 2 }] }
  expect(inventory(tree, graph)).not.toEqual(inventory(tree, leak))
})
test('partial telemetry is inconclusive', () => {
  for (const loss of [{ truncated: true }, { droppedVariables: 1 }]) {
    expect(() => inventory(tree, { ...graph, ...loss })).toThrow()
  }
})

test('a replacement cannot hide a still-running task', () => {
  const pending = new Set<string>()
  const original = { ownerPath: 'page', executionId: '1', phase: 'running' }
  trackTask(pending, original)
  trackTask(pending, { ...original, executionId: '2', phase: 'completed' })
  expect(pending.size).toBe(1)
  trackTask(pending, { ...original, phase: 'completed' })
  expect(pending.size).toBe(0)
})
