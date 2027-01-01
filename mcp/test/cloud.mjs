import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { connect, disposable } from './support.mjs'

// These artifacts live only for this disposable account. The timed entry
// plays back synthetic work, never an activity belonging to the developer.
async function verifyTaskRewards(call, read, id) {
  const dir = await mkdtemp(join(tmpdir(), 'doom-ticket-proof-'))
  try {
    const receipt = join(dir, 'recibo.json')
    const nonce = randomUUID()
    await writeFile(receipt, JSON.stringify({ occurrence: id, nonce }), { flag: 'wx' })
    const { item } = await call('task_get', { id })
    assert.equal(item.status, 'open')
    assert.equal(item.rewardSeconds, 300)
    assert.equal(item.unitSeconds, 0)
    assert.equal(item.question, 'O recibo contém o ID da ocorrência e o código de teste?')
    assert.deepEqual(JSON.parse(await readFile(receipt, 'utf8')), { occurrence: item.id, nonce })
    const submit = { id, status: 'completed', verified: true, requestId: randomUUID() }
    const result = await call('task_set', submit)
    assert.equal(result.item.status, 'completed')
    assert.equal(result.item.awardedSeconds, 300)
    assert.deepEqual(await call('task_set', submit), result)
    const tickets = (await read()).tickets
    assert.deepEqual(tickets.map(ticket => ticket.seconds), [300])
    assert.equal(tickets[0].taskId, id)
    assert.equal(tickets[0].taskTitle, item.title)
    for (const status of ['open', 'failed', 'open', 'dismissed']) {
      assert.equal((await call('task_set', { id, status })).item.status, status)
    }
    assert.equal((await read()).tickets.length, 0)

    const timed = (await call('task_create', {
      title: 'Reproduzir sessão de teste',
      description: 'Simular uma sessão de trabalho com início e fim registrados.',
      question: 'O registro dessa sessão identifica a tarefa e comprova a duração simulada?',
      unitSeconds: 60, rewardSeconds: 95
    })).item
    const log = join(dir, 'sessao.json')
    const end = Date.now()
    await writeFile(log, JSON.stringify({ occurrence: timed.id, start: end - 20 * 60000, end }), { flag: 'wx' })
    const session = JSON.parse(await readFile(log, 'utf8'))
    const current = (await call('task_get', { id: timed.id })).item
    assert.equal(session.occurrence, current.id)
    assert.equal(current.status, 'open')
    assert.equal(current.question, timed.question)
    assert.equal(current.unitSeconds, 60)
    assert.equal(current.rewardSeconds, 95)
    const minutes = (session.end - session.start) / 60000
    assert.equal(minutes, 20)
    const grant = (await call('task_set', { id: current.id, status: 'completed', verified: true, minutes })).item
    assert.equal(grant.status, 'completed')
    assert.equal(grant.minutes, minutes)
    assert.equal(grant.awardedSeconds, 1900)
    const wallet = await read()
    assert.deepEqual(wallet.tickets.map(t => t.seconds).sort((a, b) => a - b), [100, 1800])
    assert.ok(wallet.tickets.every(ticket => ticket.taskId === current.id && ticket.taskTitle === timed.title))
    assert.equal(wallet.reviews.length, 0)
    assert.equal((await call('task_set', { id: current.id, status: 'open' })).item.status, 'open')
    assert.equal((await read()).tickets.length, 0)
    console.log('Verified test receipt and simulated duration, replay, split tickets and undo passed.')
  } finally {
    await rm(dir, { recursive: true, force: true })
  }
}

async function verifyQueue(call, read, submitProof) {
  const task = (await call('task_create', {
    title: 'Conferir recibo de teste', description: 'Reproduzir sessão de treinamento.',
    question: 'O recibo comprova a duração desta sessão e identifica a ocorrência?',
    unitSeconds: 60, rewardSeconds: 20
  })).item
  const end = Date.now()
  const receipt = { occurrence: task.id, start: end - 5 * 60000, end }
  const { item } = await submitProof(task.id, { minutes: 5, evidence: JSON.stringify(receipt) })
  assert.equal(item.status, 'reviewing')
  const { reviews, total } = await call('reviews_list', { pageSize: 1 })
  assert.equal(total, 1)
  assert.equal(reviews[0].reviewId, item.reviewId)
  assert.equal(reviews[0].evidence, undefined)
  const proof = await call('review_inspect', { reviewId: item.reviewId })
  const saved = JSON.parse(proof.evidence)
  assert.deepEqual(saved, receipt)
  assert.equal(proof.question, task.question)
  assert.equal(proof.taskId, saved.occurrence)
  assert.equal(proof.unitSeconds, 60)
  assert.equal(proof.minutes, (saved.end - saved.start) / 60000)
  const decision = {
    reviewId: item.reviewId, inspectionId: proof.inspectionId, requestId: randomUUID(),
    status: 'approved', verified: true, message: 'Recibo da sessão de teste confirma cinco minutos.'
  }
  const before = (await read()).tickets.length
  const result = await call('review_decide', decision)
  assert.equal(result.awardedSeconds, 100)
  assert.deepEqual(await call('review_decide', decision), result)
  assert.equal((await read()).tickets.length, before + 1)
  assert.equal((await call('task_get', { id: task.id })).item.status, 'completed')
  assert.equal((await call('reviews_list')).total, 0)
  console.log('Verified app proof, original criterion, duration, single grant and empty queue after retry.')
}

await disposable(async ({ env, read, rotate, submitProof }) => {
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
      {
        title: 'Emitir recibo', description: 'Gravar um recibo local para a ocorrência de teste.',
        question: 'O recibo contém o ID da ocorrência e o código de teste?', rewardSeconds: 300
      },
      {
        title: 'Cama', description: 'Arrumar a cama.', question: 'A cama está arrumada?',
        rewardSeconds: 180, schedule: { mode: 'daily' }, carry: 'day'
      },
      {
        title: 'Cozinha', description: 'Limpar a pia.', question: 'A pia está limpa?',
        rewardSeconds: 600, schedule: { mode: 'weekly', weekdays: [1, 4] }, carry: 'replace'
      },
      {
        title: 'Conta', description: 'Pagar a conta.', question: 'Há um comprovante do pagamento?',
        rewardSeconds: 900, schedule: { mode: 'monthly', monthDays: [15, 31] }, dueDays: 2, dueTime: '18:15'
      },
      {
        title: 'Entrega', description: 'Entregar o relatório.', question: 'Há uma confirmação da entrega?',
        rewardSeconds: 1800, schedule: { mode: 'dates', dates: [today, tomorrow] }, dueDays: 12
      }
    ]
    const tasks = []
    for (const args of inputs) tasks.push((await call('task_create', args)).item)
    assert.deepEqual(tasks.map(item => item.rewardSeconds), inputs.map(input => input.rewardSeconds))
    await verifyTaskRewards(call, read, tasks[0].id)
    assert.equal((await call('tasks_past')).items.length, 0)
    assert.ok((await call('tasks_future')).items.some(o => o.title === 'Entrega' && o.status === 'scheduled'))
    assert.ok((await call('tasks_window', { day: today })).items.some(o => o.status === 'dismissed'))
    assert.equal((await call('task_stop', { id: tasks[1].id })).stopped, true)
    assert.ok(!(await call('tasks_future')).items.some(o => o.title === 'Cama' && o.status === 'scheduled'))
    const { icons } = await call('habit_icons', { query: 'leitura' })
    assert.ok(icons.some(i => i.id === 'book.fill'))
    const habit = (await call('habit_create', {
      title: 'Ler', icon: 'book.fill', weekdays: [weekday], dailyTarget: 1, dailyQuota: 1, weeklyQuota: 2, monthlyQuota: 3
    })).habit
    assert.equal(habit.icon, 'book.fill')
    assert.equal(habit.streakPercent, 0)
    assert.equal((await read()).tasks.find(t => t.id === habit.id).icon, 'book.fill')
    assert.equal((await call('habit_update', { taskId: habit.id, icon: '' })).habit.icon, null)
    assert.equal(habit.rewardSeconds, 180)
    assert.equal(habit.dailyLimit, 1)
    assert.ok((await call('habits_today')).habits.some(h => h.id === habit.id))
    const payload = { taskId: habit.id, requestId: randomUUID() }
    const grant = await call('habit_log', payload)
    assert.equal(grant.awardedSeconds, 180)
    assert.deepEqual([grant.dailyTarget, grant.dailyTargetProgress, grant.dailyTargetReached], [1, 1, true])
    assert.deepEqual(await call('habit_log', payload), grant)
    assert.ok(!(await call('habits_today')).habits.some(h => h.id === habit.id))
    const current = async () => (await call('habits_list')).habits.find(h => h.id === habit.id)
    const hidden = await current()
    assert.equal(hidden.canRecord, false)
    assert.deepEqual([hidden.dailyDone, hidden.weeklyDone, hidden.monthlyDone], [1, 1, 1])
    const change = { taskId: habit.id, dailyTarget: 2, dailyQuota: 0, dailyLimit: 0, rewardSeconds: 300, requestId: randomUUID() }
    const updated = await call('habit_update', change)
    assert.deepEqual(await call('habit_update', change), updated)
    assert.equal(updated.habit.rewardSeconds, 180)
    assert.equal(updated.habit.pending.rewardSeconds, 300)
    assert.equal(Date.parse(updated.habit.pending.at) - Date.parse(updated.now), 86400000)
    assert.equal(updated.habit.canRecord, true)
    assert.equal(updated.habit.dailyTargetReached, false)
    assert.equal(updated.habit.dailyTargetProgress, 1)
    assert.equal((await call('habit_log', { taskId: habit.id })).awardedSeconds, 0)
    const capped = await current()
    assert.equal(capped.canRecord, false)
    assert.deepEqual([capped.dailyDone, capped.weeklyDone, capped.monthlyDone], [2, 2, 2])
    assert.deepEqual([capped.dailyQuota, capped.weeklyQuota, capped.monthlyQuota], [0, 2, 3])
    const reopened = (await call('habit_update', { taskId: habit.id, weeklyQuota: 0 })).habit
    assert.equal(reopened.pending.at, updated.habit.pending.at)
    assert.equal(reopened.dailyTargetReached, true)
    assert.equal(reopened.canRecord, true)
    assert.equal((await call('habit_log', { taskId: habit.id })).awardedSeconds, 0)
    assert.equal((await current()).canRecord, false)
    const timed = (await call('habit_create', { title: 'Praticar', unitSeconds: 60, dailyTarget: 90, dailyLimit: 1800 })).habit
    assert.equal(timed.rewardSeconds, 20)
    const session = await call('habit_log', { taskId: timed.id, seconds: 90 })
    assert.equal(session.awardedSeconds, 30)
    assert.equal(session.dailyTargetProgress, 90)
    assert.equal(session.dailyTargetReached, true)
    assert.equal(session.canRecord, true)
    const cleared = (await call('habit_update', { taskId: timed.id, dailyTarget: null })).habit
    assert.equal(cleared.dailyTarget, null)
    assert.equal(cleared.dailyTargetProgress, 90)
    assert.equal(cleared.dailyTargetReached, false)
    const rate = (await call('habit_update', { taskId: timed.id, unitSeconds: 120, rewardSeconds: 40 })).habit
    assert.equal(rate.unitSeconds, 120)
    assert.equal(rate.rewardSeconds, 40)
    assert.ok(!rate.pending)
    const state = await read()
    assert.equal(state.tasks.length, 2)
    assert.equal(state.tickets.length, 2)
    await verifyQueue(call, read, submitProof)
    await rotate()
    const revoked = await client.callTool({ name: 'habits_today', arguments: {} })
    assert.equal(revoked.structuredContent.error, 'invalid_agentKey')
    console.log('All 17 MCP tools, schedules, targets, quotas, unpaid tracking, rate changes, replay and key revocation passed.')
  } finally { await client.close() }
})
