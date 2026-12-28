import assert from 'node:assert/strict'
import test from 'node:test'
import { createServer } from 'node:http'
import { once } from 'node:events'
import { randomUUID } from 'node:crypto'
import { connect } from './support.mjs'

async function fixture(t, handler) {
  const key = randomUUID()
  const server = createServer(async (req, res) => {
    let data = ''
    for await (const part of req) data += part
    const input = JSON.parse(data)
    assert.equal(req.method, 'POST')
    assert.equal(input.agentKey, key)
    handler(req.url, input, res)
  })
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  t.after(() => server.close())
  const client = await connect({ DOOM_TICKET_URL: 'http://127.0.0.1:' + server.address().port + '/v1/', DOOM_TICKET_KEY: key })
  t.after(() => client.close())
  return { client, key }
}

test('stdio advertises only the scoped tools and maps schedule, cursor and receipt', async t => {
  const requests = []
  const { client, key } = await fixture(t, (route, body, res) => {
    requests.push([route, body])
    res.end(JSON.stringify({ today: '2026-12-28', timezone: 'America/Sao_Paulo', items: [] }))
  })
  const { tools } = await client.listTools()
  assert.equal(tools.length, 13)
  assert.equal(tools.find(t => t.name === 'habits_list').annotations.readOnlyHint, true)
  const update = tools.find(t => t.name === 'habit_update')
  assert.equal(update.annotations.readOnlyHint, false)
  assert.deepEqual(update.inputSchema.required, ['taskId'])
  assert.equal(update.inputSchema.properties.dailyLimit.minimum, 0)
  for (const [field, days] of [['dailyQuota', 1], ['weeklyQuota', 7], ['monthlyQuota', 31]]) {
    const quota = update.inputSchema.properties[field]
    assert.equal(quota.maximum, days * 100)
    assert.ok(quota.description.includes('maximum ' + days + '.'))
  }
  assert.ok(!JSON.stringify(tools).includes(key))
  assert.ok(!tools.some(o => /delete|account|rotate|logout|login/.test(o.name)))
  const requestId = randomUUID()
  const schedule = { mode: 'weekly', weekdays: [1, 4] }
  const result = await client.callTool({ name: 'task_create', arguments: { requestId, title: 'Cozinha', schedule, carry: 'replace' } })
  assert.ok(!result.isError)
  assert.equal(result.structuredContent.requestId, requestId)
  assert.deepEqual(requests[0], ['/v1/plannerCreate', { requestId, title: 'Cozinha', schedule, carry: 'replace', agentKey: key }])
  await client.callTool({ name: 'tasks_window', arguments: { cursor: 'continue', day: '2026-12-28' } })
  assert.equal(requests[1][1].cursor, 'continue')
  const invalid = await client.callTool({ name: 'task_create', arguments: { title: 'Invalid', schedule: { mode: 'monthly', monthDays: [32] } } })
  assert.ok(invalid.isError)
  assert.equal(requests.length, 2)
})

test('hidden habits can be listed and patched without replacing unrelated settings', async t => {
  const requests = []
  const taskId = randomUUID()
  const pending = { rewardSeconds: 300, unitSeconds: 0, at: '2026-12-30T10:00:00Z' }
  const habit = { id: taskId, kind: 'photo', availableToday: false, dailyDone: 1, weeklyDone: 2, monthlyDone: 7, pending }
  const { client } = await fixture(t, (route, { agentKey, ...args }, res) => {
    requests.push([route, args])
    res.end(JSON.stringify(route === '/v1/habitsList' ? { habits: [habit] } : { habit }))
  })
  const list = await client.callTool({ name: 'habits_list', arguments: {} })
  assert.deepEqual(list.structuredContent.habits, [habit])
  const patch = { taskId, weeklyQuota: 0, dailyLimit: 0 }
  const result = await client.callTool({ name: 'habit_update', arguments: patch })
  assert.deepEqual(result.structuredContent.habit.pending, pending)
  const requestId = result.structuredContent.requestId
  assert.match(requestId, /^[0-9a-f-]{36}$/)
  const retry = { ...patch, requestId }
  await client.callTool({ name: 'habit_update', arguments: retry })
  assert.deepEqual(requests, [['/v1/habitsList', {}], ['/v1/habitUpdate', retry], ['/v1/habitUpdate', retry]])
})

test('habits accept simultaneous quotas, zero tickets, precise rates and separate legacy creates', async t => {
  const requests = []
  const { client } = await fixture(t, (route, { agentKey, requestId, ...args }, res) => {
    requests.push([route, args])
    res.end('{}')
  })
  const fixed = { title: 'Ler', weekdays: [1, 3], dailyQuota: 100, weeklyQuota: 700, monthlyQuota: 3100, dailyLimit: 0 }
  const timed = { taskId: randomUUID(), rewardSeconds: 241, unitSeconds: 60, dailyLimit: 86400 }
  const legacy = { title: 'Correr', period: 'week', quota: 4 }
  for (const args of [fixed, timed, legacy]) {
    const result = await client.callTool({ name: args.taskId ? 'habit_update' : 'habit_create', arguments: args })
    assert.ok(!result.isError)
  }
  assert.deepEqual(requests, [['/v1/habitCreate', fixed], ['/v1/habitUpdate', timed], ['/v1/habitCreate', legacy]])
})

test('invalid habit changes fail locally without sending a mutation', async t => {
  let hits = 0
  const { client } = await fixture(t, (_, body, res) => { hits++; res.end('{}') })
  for (const fields of [
    {}, { title: 'New title' }, { delete: true }, { kind: 'api' }, { quota: 1 }, { period: 'month' },
    { weekdays: [1, 1] }, { weekdays: [] }, { weekdays: [8] },
    { dailyQuota: 101 }, { weeklyQuota: 701 }, { monthlyQuota: 3101 }, { dailyQuota: -1 },
    { dailyLimit: 0, unitSeconds: 60 }, { dailyLimit: 101, unitSeconds: 0 }, { rewardSeconds: 1801 }
  ]) {
    const result = await client.callTool({ name: 'habit_update', arguments: { taskId: randomUUID(), ...fields } })
    assert.equal(result.isError, true, JSON.stringify(fields))
  }
  for (const fields of [{ dailyLimit: 101 }, { dailyQuota: 0, quota: 1 }, { period: 'week', monthlyQuota: 3 }]) {
    const result = await client.callTool({ name: 'habit_create', arguments: { title: 'Ler', ...fields } })
    assert.equal(result.isError, true)
  }
  assert.equal(hits, 0)
})

test('writes generate a retry UUID and failures never echo a request or key', async t => {
  const { client, key } = await fixture(t, (_, body, res) => {
    res.writeHead(409).end(JSON.stringify({ error: 'expired', ...body }))
  })
  const result = await client.callTool({ name: 'task_set', arguments: { id: 'a', status: 'completed' } })
  assert.equal(result.isError, true)
  assert.equal(result.structuredContent.error, 'expired')
  assert.match(result.structuredContent.requestId, /^[0-9a-f-]{36}$/)
  assert.ok(!JSON.stringify(result).includes(key))
})

test('MCP refuses redirects and never follows an insecure remote origin', async t => {
  let hits = 0
  const { client } = await fixture(t, (_, body, res) => {
    hits++
    res.writeHead(307, { Location: '/other' }).end()
  })
  const result = await client.callTool({ name: 'tasks_today', arguments: {} })
  assert.equal(result.structuredContent.error, 'connection_failed')
  assert.equal(hits, 1)
  const remote = await connect({ DOOM_TICKET_KEY: randomUUID(), DOOM_TICKET_URL: 'http://example.org/v1/' })
  t.after(() => remote.close())
  assert.equal((await remote.callTool({ name: 'habits_today', arguments: {} })).structuredContent.error, 'not_connected')
})
