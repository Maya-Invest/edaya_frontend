import assert from 'node:assert/strict'

// Compare owner types and live listener counts independently of monotonic IDs.
// Terminal task history may remain in the relay after a controller is gone.
export function inventory(tree: any, graph: any) {
  assert(
    !graph.truncated && !graph.droppedVariables,
    'Incomplete reactive graph',
  )
  const owners = new Set<string>()
  const scopes = new Set<number>()
  const registrations: string[] = []
  function visit(node: any) {
    assert(
      !node.progress?.isClosing && !node.progress?.pendingInitializations,
      'Unsettled scope',
    )
    scopes.add(node.id)
    for (const dependency of node.dependencies) {
      const id = node.id + ':' + dependency.key
      assert(!owners.has(id), 'Duplicate registration')
      owners.add(id)
      registrations.push(dependency.key)
    }
    node.children.forEach(visit)
  }
  tree.roots.forEach(visit)
  const variables = graph.variables.map((v: any) => {
    assert(scopes.has(v.scopeId) && owners.has(v.ownerId), 'Orphaned reactive')
    assert(owners.has(v.cleanupOwnerId), 'Missing cleanup owner')
    return [v.ownerId.split(':').slice(1).join(':'), v.listenerCount]
  })
  return {
    scopes: scopes.size,
    registrations: registrations.sort(),
    variables: variables.sort(),
  }
}

// Execution IDs distinguish a cancelled read from its replacement. The relay
// also retains historical task trees, so tree presence alone is inconclusive.
export function trackTask(pending: Set<string>, task: any) {
  assert(task.ownerPath && task.executionId && task.phase, 'Incomplete task')
  const key = JSON.stringify([task.ownerPath, task.executionId])
  if (task.phase === 'completed') pending.delete(key)
  else pending.add(key)
}
