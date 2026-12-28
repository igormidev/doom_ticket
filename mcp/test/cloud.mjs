import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { connect, disposable } from './support.mjs'

await disposable(async ({ env, read, rotate }) => {
  const client = await connect(env)
  try {
    const call = async (name, args = {}) => {
      const result = await client.callTool({ name, arguments: args })
      assert.ok(!result.isError, name + ' ' + (result.structuredContent?.error ?? 'failed'))
      return result.structuredContent
    }
    const { today, items } = await call('tasks_today')
    assert.deepEqual(items, [])
    const day = new Date(today + 'T00:00:00Z')
    const weekday = day.getUTCDay() || 7
    const tomorrow = new Date(+day + 86400000).toISOString().slice(0, 10)
    const inputs = [
      { title: 'Dentista' },
      { title: 'Cama', schedule: { mode: 'daily' }, carry: 'day' },
      { title: 'Cozinha', schedule: { mode: 'weekly', weekdays: [1, 4] }, carry: 'replace' },
      { title: 'Conta', schedule: { mode: 'monthly', monthDays: [15, 31] }, dueDays: 2, dueTime: '18:15' },
      { title: 'Entrega', schedule: { mode: 'dates', dates: [today, tomorrow] }, dueDays: 12 }
    ]
    const tasks = []
    for (const args of inputs) tasks.push((await call('task_create', args)).item)
    const id = tasks[0].id
    assert.equal((await call('task_get', { id })).item.title, 'Dentista')
    for (const status of ['completed', 'open', 'failed', 'open', 'dismissed']) {
      assert.equal((await call('task_set', { id, status })).item.status, status)
    }
    assert.equal((await call('tasks_past')).items.length, 0)
    assert.ok((await call('tasks_future')).items.some(o => o.title === 'Entrega' && o.status === 'scheduled'))
    assert.ok((await call('tasks_window', { day: today })).items.some(o => o.status === 'dismissed'))
    assert.equal((await call('task_stop', { id: tasks[1].id })).stopped, true)
    assert.ok(!(await call('tasks_future')).items.some(o => o.title === 'Cama' && o.status === 'scheduled'))
    const habit = (await call('habit_create', {
      title: 'Ler', weekdays: [weekday], quota: 1, period: 'month', rewardSeconds: 40
    })).habit
    assert.ok((await call('habits_today')).habits.some(h => h.id === habit.id))
    const payload = { taskId: habit.id, requestId: randomUUID() }
    const grant = await call('habit_log', payload)
    assert.equal(grant.awardedSeconds, 40)
    assert.deepEqual(await call('habit_log', payload), grant)
    assert.ok(!(await call('habits_today')).habits.some(h => h.id === habit.id))
    const timed = (await call('habit_create', { title: 'Praticar', unitSeconds: 60, rewardSeconds: 20, dailyLimit: 1800 })).habit
    assert.equal((await call('habit_log', { taskId: timed.id, seconds: 90 })).awardedSeconds, 30)
    const state = await read()
    assert.equal(state.tasks.length, 2)
    assert.equal(state.tickets.length, 2)
    await rotate()
    const revoked = await client.callTool({ name: 'habits_today', arguments: {} })
    assert.equal(revoked.structuredContent.error, 'invalid_agentKey')
    console.log('All 11 MCP tools, four schedules, ticket issuance, replay, state changes and key revocation passed.')
  } finally { await client.close() }
})
