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
      title: 'Ler', weekdays: [weekday], dailyQuota: 1, weeklyQuota: 2, monthlyQuota: 3
    })).habit
    assert.equal(habit.rewardSeconds, 180)
    assert.equal(habit.dailyLimit, 1)
    assert.ok((await call('habits_today')).habits.some(h => h.id === habit.id))
    const payload = { taskId: habit.id, requestId: randomUUID() }
    const grant = await call('habit_log', payload)
    assert.equal(grant.awardedSeconds, 180)
    assert.deepEqual(await call('habit_log', payload), grant)
    assert.ok(!(await call('habits_today')).habits.some(h => h.id === habit.id))
    const current = async () => (await call('habits_list')).habits.find(h => h.id === habit.id)
    const hidden = await current()
    assert.equal(hidden.canRecord, false)
    assert.deepEqual([hidden.dailyDone, hidden.weeklyDone, hidden.monthlyDone], [1, 1, 1])
    const change = { taskId: habit.id, dailyQuota: 0, dailyLimit: 0, rewardSeconds: 300, requestId: randomUUID() }
    const updated = await call('habit_update', change)
    assert.deepEqual(await call('habit_update', change), updated)
    assert.equal(updated.habit.rewardSeconds, 180)
    assert.equal(updated.habit.pending.rewardSeconds, 300)
    assert.equal(Date.parse(updated.habit.pending.at) - Date.parse(updated.now), 86400000)
    assert.equal(updated.habit.canRecord, true)
    assert.equal((await call('habit_log', { taskId: habit.id })).awardedSeconds, 0)
    const capped = await current()
    assert.equal(capped.canRecord, false)
    assert.deepEqual([capped.dailyDone, capped.weeklyDone, capped.monthlyDone], [2, 2, 2])
    assert.deepEqual([capped.dailyQuota, capped.weeklyQuota, capped.monthlyQuota], [0, 2, 3])
    const reopened = (await call('habit_update', { taskId: habit.id, weeklyQuota: 0 })).habit
    assert.equal(reopened.pending.at, updated.habit.pending.at)
    assert.equal((await call('habit_log', { taskId: habit.id })).awardedSeconds, 0)
    assert.equal((await current()).canRecord, false)
    const timed = (await call('habit_create', { title: 'Praticar', unitSeconds: 60, dailyLimit: 1800 })).habit
    assert.equal(timed.rewardSeconds, 20)
    assert.equal((await call('habit_log', { taskId: timed.id, seconds: 90 })).awardedSeconds, 30)
    const rate = (await call('habit_update', { taskId: timed.id, unitSeconds: 120, rewardSeconds: 40 })).habit
    assert.equal(rate.unitSeconds, 120)
    assert.equal(rate.rewardSeconds, 40)
    assert.ok(!rate.pending)
    const state = await read()
    assert.equal(state.tasks.length, 2)
    assert.equal(state.tickets.length, 2)
    await rotate()
    const revoked = await client.callTool({ name: 'habits_today', arguments: {} })
    assert.equal(revoked.structuredContent.error, 'invalid_agentKey')
    console.log('All 13 MCP tools, schedules, quotas, unpaid tracking, rate changes, replay and key revocation passed.')
  } finally { await client.close() }
})
