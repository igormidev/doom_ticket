import assert from 'node:assert/strict'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { fileURLToPath } from 'node:url'
import { randomUUID } from 'node:crypto'

export async function connect(env = {}) {
  const transport = new StdioClientTransport({
    command: process.execPath,
    args: [fileURLToPath(new URL('../server.mjs', import.meta.url))],
    env
  })
  const client = new Client({ name: 'doom-ticket-test', version: '1.0.0' })
  await client.connect(transport)
  return client
}

// This identity is created here and its token never reaches the MCP.
export async function disposable(run) {
  const url = process.env.DOOM_TEST_URL ?? 'https://doomticket.serverpod.space/v1/'
  const post = async (route, args, token) => {
    const headers = { 'content-type': 'application/json' }
    if (token) headers.Authorization = 'Bearer ' + token
    const response = await fetch(url + route, {
      method: 'POST', headers, redirect: 'error', signal: AbortSignal.timeout(45000),
      body: JSON.stringify({ platform: 'mac', ...args })
    })
    if (!response.ok) throw new Error(route + ' returned ' + response.status)
    return response.json()
  }
  const email = 'mcp-' + randomUUID() + '@example.com'
  const { token } = await post('register', { email, password: randomUUID(), timezone: 'America/Sao_Paulo' })
  if (!token) throw Error('Missing disposable session')
  try {
    const account = await post('state', {}, token)
    if (account.email !== email || !account.agentKey) throw Error('Unexpected test account')
    await run({
      env: { DOOM_TICKET_KEY: account.agentKey, DOOM_TICKET_URL: url },
      read: () => post('state', {}, token),
      submitProof: (id, proof) => post('plannerSet', {
        id, status: 'completed', requestId: randomUUID(), ...proof
      }, token),
      rotate: () => post('rotateAgentKey', { confirm: true, requestId: randomUUID() }, token)
    })
  } finally {
    await post('delete', { confirm: true }, token)
    await assert.rejects(post('state', {}, token), /returned 401/)
    console.log('Disposable account removed and session revoked.')
  }
}
