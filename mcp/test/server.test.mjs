import assert from 'node:assert/strict'
import test from 'node:test'
import { createServer } from 'node:http'
import { once } from 'node:events'
import { randomUUID } from 'node:crypto'
import { connect } from './support.mjs'

const obligation = {
  title: 'Cozinha', description: 'Lavar e guardar a louça.',
  question: 'A pia está vazia e a louça guardada?', rewardSeconds: 300
}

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
  assert.equal(tools.length, 17)
  assert.equal(tools.find(t => t.name === 'reviews_list').annotations.readOnlyHint, true)
  assert.equal(tools.find(t => t.name === 'review_decide').annotations.destructiveHint, true)
  const create = tools.find(t => t.name === 'task_create').inputSchema
  assert.deepEqual(create.required, ['title', 'description', 'question', 'rewardSeconds'])
  assert.equal(create.properties.rewardSeconds.minimum, 1)
  assert.equal(create.properties.rewardSeconds.maximum, 1800)
  assert.equal(create.properties.question.maxLength, 2048)
  const complete = tools.find(t => t.name === 'task_set').inputSchema
  assert.equal(complete.properties.verified.type, 'boolean')
  assert.equal(complete.properties.minutes.maximum, 1440)
  assert.deepEqual(tools.find(t => t.name === 'habit_create').inputSchema.required, ['title'])
  assert.equal(tools.find(t => t.name === 'habits_list').annotations.readOnlyHint, true)
  const update = tools.find(t => t.name === 'habit_update')
  assert.equal(update.annotations.readOnlyHint, false)
  assert.deepEqual(update.inputSchema.required, ['taskId'])
  assert.equal(update.inputSchema.properties.dailyLimit.minimum, 0)
  for (const name of ['habit_create', 'habit_update']) {
    assert.ok(tools.find(t => t.name === name).inputSchema.properties.dailyTarget)
  }
  for (const [field, days] of [['dailyQuota', 1], ['weeklyQuota', 7], ['monthlyQuota', 31]]) {
    const quota = update.inputSchema.properties[field]
    assert.equal(quota.maximum, days * 100)
    assert.ok(quota.description.includes('maximum ' + days + '.'))
  }
  assert.ok(!JSON.stringify(tools).includes(key))
  assert.ok(!tools.some(o => /delete|account|rotate|logout|login/.test(o.name)))
  const requestId = randomUUID()
  const schedule = { mode: 'weekly', weekdays: [1, 4] }
  const result = await client.callTool({ name: 'task_create', arguments: { requestId, ...obligation, schedule, carry: 'replace' } })
  assert.ok(!result.isError)
  assert.equal(result.structuredContent.requestId, requestId)
  assert.deepEqual(requests[0], ['/v1/plannerCreate', { requestId, ...obligation, schedule, carry: 'replace', agentKey: key }])
  await client.callTool({ name: 'tasks_window', arguments: { cursor: 'continue', day: '2026-12-28' } })
  assert.equal(requests[1][1].cursor, 'continue')
  const invalid = await client.callTool({ name: 'task_create', arguments: { ...obligation, schedule: { mode: 'monthly', monthDays: [32] } } })
  assert.ok(invalid.isError)
  assert.equal(requests.length, 2)
})

test('tasks require descriptions, criteria and exact fixed or timed rewards', async t => {
  const requests = []
  const { client } = await fixture(t, (route, { agentKey, requestId, ...args }, res) => {
    requests.push([route, args])
    res.end('{}')
  })
  const create = fields => client.callTool({ name: 'task_create', arguments: { ...obligation, ...fields } })
  for (const fields of [
    { description: undefined }, { description: '   ' }, { description: 'a'.repeat(2049) },
    { question: undefined }, { question: '\n' }, { question: 'a'.repeat(2049) },
    { rewardSeconds: undefined }, { rewardSeconds: 0 }, { rewardSeconds: 1801 }, { rewardSeconds: 3.5 },
    { unitSeconds: 1 }, { unitSeconds: 120 }
  ]) {
    assert.equal((await create(fields)).isError, true)
  }
  assert.equal(requests.length, 0)
  for (const rewardSeconds of [180, 300, 600, 900, 1800, 270, 1]) {
    const fields = { rewardSeconds, unitSeconds: 0 }
    assert.equal((await create(fields)).isError, false)
    assert.deepEqual(requests.at(-1), ['/v1/plannerCreate', { ...obligation, ...fields }])
  }
  const timed = { rewardSeconds: 20, unitSeconds: 60 }
  assert.equal((await create(timed)).isError, false)
  assert.deepEqual(requests.at(-1), ['/v1/plannerCreate', { ...obligation, ...timed }])
})

test('only verified completions are forwarded and task_set cannot upload proof', async t => {
  const requests = []
  const { client } = await fixture(t, (route, { agentKey, requestId, ...args }, res) => {
    requests.push([route, args])
    res.end('{}')
  })
  const id = randomUUID() + ':2030-02-19'
  const set = fields => client.callTool({ name: 'task_set', arguments: { id, ...fields } })
  const completed = { status: 'completed', verified: true }
  for (const verified of [undefined, false]) {
    const result = await set({ ...completed, verified })
    assert.equal(result.isError, true)
    assert.equal(result.structuredContent.error, 'verification_required')
  }
  for (const fields of [
    { ...completed, image: 'test' }, { ...completed, evidence: 'test' }, { ...completed, minutes: 0 },
    { ...completed, minutes: 1441 }, { ...completed, minutes: 1.5 }, { ...completed, status: 'open' },
    { status: 'dismissed', minutes: 1 }, { status: 'reviewing' }
  ]) {
    assert.equal((await set(fields)).isError, true)
  }
  assert.equal(requests.length, 0)
  for (const fields of [completed, { ...completed, minutes: 1 }, { ...completed, minutes: 1440 }, { status: 'open' }, { status: 'failed' }, { status: 'dismissed' }]) {
    assert.equal((await set(fields)).isError, false)
    assert.deepEqual(requests.at(-1), ['/v1/plannerSet', { id, ...fields }])
  }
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

test('daily targets are independent of quotas and accept partial edits and clears', async t => {
  const requests = []
  const { client } = await fixture(t, (route, { agentKey, requestId, ...args }, res) => {
    requests.push([route, args])
    res.end('{}')
  })
  const taskId = randomUUID()
  const cases = [
    { title: 'Ler', dailyTarget: 1 },
    { title: 'Ler', dailyTarget: 2, dailyLimit: 3 },
    { title: 'Ler', dailyTarget: 2, dailyLimit: 2 },
    { title: 'Ler', dailyTarget: 2, dailyLimit: 1, dailyQuota: 2 },
    { title: 'Ler', dailyTarget: 100, dailyLimit: 0 },
    { title: 'Treino', dailyTarget: 2700, unitSeconds: 60, dailyLimit: 1800 },
    { taskId, dailyTarget: 86400 }, { taskId, dailyTarget: 0 }, { taskId, dailyTarget: null }
  ]
  for (const args of cases) {
    const result = await client.callTool({ name: args.taskId ? 'habit_update' : 'habit_create', arguments: args })
    assert.equal(result.isError, false)
  }
  assert.deepEqual(requests, cases.map(args => [args.taskId ? '/v1/habitUpdate' : '/v1/habitCreate', args]))
})

test('fixed targets above one require an explicit budget and enough daily capacity on creation', async t => {
  let hits = 0
  const { client } = await fixture(t, (_, body, res) => { hits++; res.end('{}') })
  for (const fields of [{}, { dailyQuota: 2 }, { dailyLimit: 1 }, { dailyLimit: 2, dailyQuota: 1 }]) {
    const result = await client.callTool({
      name: 'habit_create', arguments: { title: 'Ler', dailyTarget: 2, ...fields }
    })
    assert.equal(result.isError, true)
    assert.equal(result.structuredContent.error, 'target_over_daily_limit')
    assert.match(result.structuredContent.hint, /dailyLimit/)
  }
  assert.equal(hits, 0)
})

test('invalid habit changes fail locally without sending a mutation', async t => {
  let hits = 0
  const { client } = await fixture(t, (_, body, res) => { hits++; res.end('{}') })
  for (const fields of [
    {}, { title: 'New title' }, { delete: true }, { kind: 'api' }, { quota: 1 }, { period: 'month' },
    { weekdays: [1, 1] }, { weekdays: [] }, { weekdays: [8] },
    { dailyQuota: 101 }, { weeklyQuota: 701 }, { monthlyQuota: 3101 }, { dailyQuota: -1 },
    { dailyTarget: -1 }, { dailyTarget: 1.5 }, { dailyTarget: 86401 }, { dailyTarget: 101, unitSeconds: 0 },
    { dailyLimit: 0, unitSeconds: 60 }, { dailyLimit: 101, unitSeconds: 0 }, { rewardSeconds: 1801 }
  ]) {
    const result = await client.callTool({ name: 'habit_update', arguments: { taskId: randomUUID(), ...fields } })
    assert.equal(result.isError, true, JSON.stringify(fields))
  }
  for (const fields of [{ dailyTarget: 101 }, { dailyLimit: 101 }, { dailyQuota: 0, quota: 1 }, { period: 'week', monthlyQuota: 3 }]) {
    const result = await client.callTool({ name: 'habit_create', arguments: { title: 'Ler', ...fields } })
    assert.equal(result.isError, true)
  }
  assert.equal(hits, 0)
})

test('writes generate a retry UUID and failures never echo a request or key', async t => {
  const { client, key } = await fixture(t, (_, body, res) => {
    res.writeHead(409).end(JSON.stringify({ error: 'expired', ...body }))
  })
  const result = await client.callTool({ name: 'task_set', arguments: { id: 'a', status: 'completed', verified: true } })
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

test('icon discovery is local, bilingual, accent insensitive and limited to habits', async t => {
  const requests = []
  const { client } = await fixture(t, (route, body, res) => {
    requests.push(body)
    res.end('{}')
  })
  const call = (name, args) => client.callTool({ name, arguments: args })
  const catalog = (await call('habit_icons', {})).structuredContent.icons
  assert.ok(catalog.length >= 80)
  for (const [query, id] of [
    ['academia', 'dumbbell.fill'], ['ESCOVACAO', 'mouth.fill'], ['reading', 'book.fill'],
    ['ir à academia', 'dumbbell.fill'], ['escovar os dentes', 'mouth.fill'], ['go to the gym', 'dumbbell.fill']
  ]) {
    const { icons } = (await call('habit_icons', { query })).structuredContent
    assert.ok(icons.some(icon => icon.id === id))
  }
  assert.ok((await call('habit_create', { title: 'Ler', icon: 'not-a-real-symbol' })).isError)
  assert.ok((await call('task_create', { ...obligation, icon: 'book.fill' })).isError)
  assert.equal(requests.length, 0)
  await call('habit_create', { title: 'Ler', icon: 'book.fill' })
  await call('habit_update', { taskId: randomUUID(), icon: '' })
  assert.deepEqual(requests.map(r => r.icon), ['book.fill', ''])
})

test('queued proof is inspected individually and its image appears only in the image block', async t => {
  const reviewId = randomUUID()
  const image = Buffer.from('fake-jpeg').toString('base64')
  const row = { reviewId, kind: 'planner', status: 'pending', hasImage: true }
  const details = { ...row, question: 'Há um recibo?', evidence: 'recibo', inspectionId: 'test==' }
  const { client } = await fixture(t, (route, { agentKey, ...body }, res) => {
    if (route === '/v1/reviewsList') {
      assert.deepEqual(body, { page: 1, pageSize: 3 })
      return res.end(JSON.stringify({ reviews: [row], total: 4 }))
    }
    assert.equal(route, '/v1/reviewInspect')
    assert.deepEqual(body, { reviewId })
    res.end(JSON.stringify({ ...details, image }))
  })
  const list = await client.callTool({ name: 'reviews_list', arguments: { page: 1, pageSize: 3 } })
  assert.deepEqual(list.structuredContent.reviews, [row])
  const proof = await client.callTool({ name: 'review_inspect', arguments: { reviewId } })
  assert.deepEqual(proof.structuredContent, details)
  assert.deepEqual(JSON.parse(proof.content[0].text), details)
  assert.deepEqual(proof.content[1], { type: 'image', data: image, mimeType: 'image/jpeg' })
})

test('missing image cannot be silently replaced by the submission text', async t => {
  const { client } = await fixture(t, (_, __, res) =>
    res.end(JSON.stringify({ hasImage: true, evidence: 'prova anexada', inspectionId: 'private' })))
  const proof = await client.callTool({ name: 'review_inspect', arguments: { reviewId: randomUUID() } })
  assert.ok(proof.isError)
  assert.equal(proof.structuredContent.error, 'evidence_required')
  assert.ok(!JSON.stringify(proof).includes('private'))
})

test('a decision requires inspection, reason and explicit verification on approval and supports safe retries', async t => {
  const requests = []
  const { client } = await fixture(t, (route, { agentKey, ...args }, res) => {
    assert.equal(route, '/v1/reviewDecide')
    requests.push(args)
    if (requests.length === 1) return res.destroy()
    res.end(JSON.stringify({ status: args.status }))
  })
  const decide = args => client.callTool({ name: 'review_decide', arguments: args })
  const base = { reviewId: randomUUID(), inspectionId: 'receipt==', message: 'Recibo conferido.', status: 'approved' }
  const verified = { ...base, verified: true }
  for (const input of [base, { ...verified, verified: false }, { ...verified, inspectionId: undefined },
    { ...verified, message: ' ' }, { ...verified, status: 'rejected' }, { ...verified, minutes: 30 }]) {
    assert.ok((await decide(input)).isError)
  }
  assert.equal(requests.length, 0)
  const lost = await decide(verified)
  assert.equal(lost.structuredContent.error, 'connection_failed')
  const { requestId } = lost.structuredContent
  assert.deepEqual(requests[0], { ...base, requestId })
  assert.equal((await decide({ ...verified, requestId })).structuredContent.status, 'approved')
  assert.deepEqual(requests[1], requests[0])
  assert.equal((await decide({ ...base, status: 'rejected', message: 'Comprovante de outro mês.' })).structuredContent.status, 'rejected')
})
