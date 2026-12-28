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
  assert.equal(tools.length, 11)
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
