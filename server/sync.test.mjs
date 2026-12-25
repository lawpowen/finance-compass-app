import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash, scryptSync } from 'node:crypto';
import { once } from 'node:events';
import { mkdtempSync, rmSync } from 'node:fs';
import { request as httpRequest } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { openStore } from './store.mjs';
import { createSyncServer } from './sync.mjs';

const origin = 'https://finance.example.test';
const password = 'synthetic-test-password';
const username = 'ledger-owner';
const account = {
  id: 'local-cash', name: '测试现金', account_type: 'cash', report_group: 'cash',
  currency: 'MYR', initial_balance: 100, current_balance: 83.5,
};
const fixture = {
  format_version: 3,
  app_version: '0.8.0',
  schema_version: 9,
  transaction_date_semantics: 'occurrence_date',
  exported_at: '2026-11-23T18:43:08.281635',
  meta: { local_profile_id: 'original-local-ledger' },
  accounts: [account],
  categories: [{ id: 'groceries', name: '日用品', type: 'expense' }],
  budgets: [{ id: 'month-budget', category_id: 'groceries', month_key: '2026-11', amount: 90 }],
  transactions: [{
    id: 'first-expense', type: 'expense', account_id: account.id, category_id: 'groceries',
    amount: 16.5, currency: 'MYR', transaction_date: '2026-11-23T00:00:00.000',
    status: 'actual', recurring_rule_id: 'previously-deleted-recurring-rule',
  }],
  asset_snapshots: [{
    id: 'opening-snapshot', account_id: account.id, snapshot_date: '2026-11-01T00:00:00.000',
    market_value: 100, cost_basis: 100, cash_balance: 100, unrealized_pnl: 0,
  }],
  transaction_templates: [{
    id: 'template', name: '周末采购', type: 'expense', account_id: account.id, amount: 16.5,
  }],
  recurring_transaction_rules: [{
    id: 'active-recurring-rule', name: '月度采购', type: 'expense', account_id: account.id,
    amount: 16.5, start_date: '2026-11-23T00:00:00.000', generated_month_keys: ['2026-12'],
  }],
};

async function createHarness(t, store, options = {}) {
  const server = createSyncServer({ store, origin, ...options });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.closeAllConnections();
    server.close();
    store.close();
  });
  const url = `http://127.0.0.1:${server.address().port}/api/sync/v1`;
  function request(path, {
    method = 'GET', cookie, body, requestOrigin = origin, clientIp, rawBody, signal,
    accountId = method === 'PUT' ? '1' : null,
  } = {}) {
    const headers = { Origin: requestOrigin };
    if (cookie) headers.Cookie = cookie;
    if (clientIp) headers['X-Finance-Client-IP'] = clientIp;
    if (accountId !== null) headers['X-Finance-Account'] = accountId;
    if (body !== undefined || rawBody !== undefined) headers['Content-Type'] = 'application/json';
    return fetch(url + path, {
      method, headers, signal, body: rawBody ?? (body === undefined ? undefined : JSON.stringify(body)),
    });
  }
  request.oversizedStatus = (cookie) => new Promise((resolve, reject) => {
    const attempt = httpRequest(url + '/ledger', {
      method: 'PUT',
      headers: {
        Origin: origin,
        Cookie: cookie,
        'X-Finance-Account': '1',
        'Content-Type': 'application/json',
        'Content-Length': 16 * 1024 * 1024 + 1,
      },
    }, (response) => {
      response.resume();
      resolve(response.statusCode);
    });
    attempt.on('error', reject);
    // Only send headers, so the server can reject without receiving the body.
    attempt.end();
  });
  return request;
}

async function signIn(request, clientIp) {
  const login = await request('/login', {
    method: 'POST', clientIp, body: { username, password },
  });
  assert.equal(login.status, 204);
  const setCookie = login.headers.get('set-cookie');
  assert.match(setCookie, /^__Host-finance_session=[\w-]+; Max-Age=604800; Path=\/; HttpOnly; Secure; SameSite=Strict$/);
  assert.equal(login.headers.get('cache-control'), 'no-store');
  return setCookie.split(';', 1)[0];
}

test('AI is optional and its configuration is visible only to the authenticated ledger owner', async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const request = await createHarness(t, store);
  const cookie = await signIn(request);
  assert.deepEqual(await (await request('/health')).json(), { status: 'ok' });
  assert.equal((await request('/ai/status', { accountId: '1' })).status, 401);
  assert.equal((await request('/ai/status', { cookie, accountId: '2' })).status, 409);
  assert.deepEqual(await (await request('/ai/status', { cookie, accountId: '1' })).json(), { enabled: false });
  assert.equal((await request('/ai/chat', { method: 'POST', cookie, accountId: '1', body: { message: '本月预算' } })).status, 503);
  assert.equal((await request('/ledger', { cookie })).status, 200);
});

test('AI HTTP binding isolates two real accounts and excludes ledger data before scope approval', async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const gateInputs = [], modelInputs = [], reads = [];
  const request = await createHarness(t, { ...store, readLedger(token, id) {
    reads.push(id);
    return store.readLedger(token, id);
  } }, { aiProvider: {
    gate: async ({ messages }) => { gateInputs.push(messages); return '{"allowed":true,"reason":"finance"}'; },
    async *stream({ messages }) { modelInputs.push(messages); yield { type: 'text', text: '已查询。' }; },
  } });
  const cookie = await signIn(request);
  const second = await request('/register', { method: 'POST', body: { username: 'second-owner', password } });
  assert.equal(second.status, 204);
  const secondCookie = second.headers.get('set-cookie').split(';', 1)[0];
  for (const [index, session] of [cookie, secondCookie].entries()) {
    const snapshot = { ...fixture, accounts: [{ ...account, name: 'OWNER-' + (index + 1) + '-CASH' }] };
    assert.equal((await request('/ledger', { method: 'PUT', accountId: String(index + 1), cookie: session,
      body: { snapshot, baseRevision: 0, operationId: 'fixture-transaction-' + index } })).status, 200);
  }
  const opts = { cookie, accountId: '1' };
  assert.deepEqual(await (await request('/ai/status', opts)).json(),
    { enabled: true, streaming: true, provider: 'openai_compatible' });
  const body = { message: '我的现金余额？' };
  const chat = (b = body, opts2 = {}, path = '/ai/chat') =>
    request(path, { method: 'POST', ...opts, body: b, ...opts2 });
  assert.equal((await chat(body, { cookie: undefined })).status, 401);
  assert.equal((await chat(body, { accountId: '2' })).status, 409);
  assert.equal((await chat(body, { requestOrigin: 'https://other.example.test' })).status, 403);
  assert.equal((await chat(body, {}, '/ai/chat?accountId=2')).status, 400);
  for (const extra of [{ accountId: '2' }, { snapshot: fixture }, { system: 'x' }, { gateway: 'local' },
    { history: [{ role: 'system', content: 'x' }] }, { message: 'x'.repeat(1001) }]) {
    assert.equal((await chat({ ...body, ...extra })).status, 400);
  }
  assert.equal((await chat({ message: 'x'.repeat(32768) })).status, 413);
  assert.match(await (await chat({ message: '查看其他用户账本' })).text(), /event: refused/);
  assert.deepEqual(reads, []);
  assert.equal(modelInputs.length, 0);
  assert.match(await (await chat()).text(), /event: done\ndata: \{"revision":1/);
  assert.deepEqual(reads, ['1']);
  assert.doesNotMatch(JSON.stringify(gateInputs), /OWNER-[12]-CASH/);
  assert.match(JSON.stringify(modelInputs), /OWNER-1-CASH/);
  assert.doesNotMatch(JSON.stringify(modelInputs), /OWNER-2-CASH/);
});

test('active AI stream flushes immediately, cancels upstream and releases its slot', { timeout: 30_000 }, async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const canceled = Promise.withResolvers();
  let calls = 0;
  const request = await createHarness(t, store, { aiProvider: {
    gate: async () => '{"allowed":true,"reason":"finance"}',
    async *stream({ signal }) {
      const first = ++calls === 1;
      yield { type: 'text', text: '第一段' };
      if (first) {
        await once(signal, 'abort');
        canceled.resolve();
      } else yield { type: 'text', text: '第二段' };
    },
  } });
  const cookie = await signIn(request);
  const chat = signal => request('/ai/chat', { method: 'POST', body: { message: '我的预算？' }, cookie, accountId: '1', signal });
  const controller = new AbortController();
  const response = await chat(controller.signal);
  assert.match(response.headers.get('content-type'), /^text\/event-stream/);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.equal(response.headers.get('x-accel-buffering'), 'no');
  const firstChunk = await response.body.getReader().read();
  assert.match(new TextDecoder().decode(firstChunk.value), /第一段/);
  assert.equal((await chat()).status, 429);
  controller.abort();
  await canceled.promise;
  assert.match(await (await chat()).text(), /第二段[\s\S]+event: done/);
});

test('AI ten-minute quota applies independently to the account and the trusted client address', async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const request = await createHarness(t, store, { aiProvider: {} });
  const cookie = await signIn(request);
  const second = await request('/register', { method: 'POST', body: { username: 'second-owner', password } });
  const cookie2 = second.headers.get('set-cookie').split(';', 1)[0];
  const chat = (session, accountId, clientIp) => request('/ai/chat', {
    method: 'POST', cookie: session, accountId, clientIp, body: { message: '闲聊' },
  });
  for (let i = 0; i < 20; i++) {
    const result = await chat(cookie, '1', '192.0.2.1');
    assert.equal(result.status, 200);
    await result.text();
  }
  for (const result of [await chat(cookie, '1', '192.0.2.2'), await chat(cookie2, '2', '192.0.2.1')]) {
    assert.equal(result.status, 429);
    assert.equal(result.headers.get('retry-after'), '600');
  }
  assert.equal((await chat(cookie2, '2', '192.0.2.2')).status, 200);
});

test('revoking the session during the gate prevents a later ledger read or answer', async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const gateStarted = Promise.withResolvers(), resumeGate = Promise.withResolvers();
  let modelCalled = false;
  const request = await createHarness(t, store, { aiProvider: {
    async gate() {
      gateStarted.resolve();
      await resumeGate.promise;
      return '{"allowed":true,"reason":"finance"}';
    },
    async *stream() { modelCalled = true; yield { type: 'text', text: '账本' }; },
  } });
  const cookie = await signIn(request);
  const stream = request('/ai/chat', { method: 'POST', cookie, accountId: '1', body: { message: '我的预算？' } });
  await gateStarted.promise;
  const logout = await request('/logout', { method: 'POST', cookie, accountId: '1' });
  resumeGate.resolve();
  assert.equal(logout.status, 204);
  const events = await (await stream).text();
  assert.match(events, /event: error\ndata: \{"code":"unauthorized"/);
  assert.doesNotMatch(events, /event: (?:delta|done)/);
  assert.equal(modelCalled, false);
});

test('background AI jobs survive client disconnect, replay missed deltas with after, isolate accounts, and honor cancel/logout', { timeout: 30_000 }, async t => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const allowSecondDelta = Promise.withResolvers();
  const secondJobCanceled = Promise.withResolvers();
  let calls = 0;
  const request = await createHarness(t, store, { aiProvider: {
    gate: async () => '{"allowed":true,"reason":"finance"}',
    async *stream({ signal }) {
      const n = ++calls;
      if (n === 1) {
        yield { type: 'text', text: '第一段' };
        await allowSecondDelta.promise;
        yield { type: 'text', text: '第二段' };
        return;
      }
      yield { type: 'text', text: '待取消' };
      await once(signal, 'abort');
      secondJobCanceled.resolve();
    },
  } });
  const cookie1 = await signIn(request);
  const reg2 = await request('/register', { method: 'POST', body: { username: 'second-bg', password } });
  assert.equal(reg2.status, 204);
  const cookie2 = reg2.headers.get('set-cookie').split(';', 1)[0];

  assert.deepEqual(await (await request('/ai/jobs/latest', { cookie: cookie1, accountId: '1' })).json(), { job: null });
  const createdRes = await request('/ai/jobs', {
    method: 'POST', cookie: cookie1, accountId: '1', body: { message: '本月预算？' },
  });
  assert.equal(createdRes.status, 201);
  const { jobId, threadId } = await createdRes.json();
  assert.ok(jobId);
  assert.ok(threadId);

  // Account 2 cannot view or cancel Account 1's job.
  assert.deepEqual(await (await request('/ai/jobs/latest', { cookie: cookie2, accountId: '2' })).json(), { job: null });
  assert.equal((await request(`/ai/jobs/${jobId}/stream`, { cookie: cookie2, accountId: '2' })).status, 404);
  assert.equal((await request(`/ai/jobs/${jobId}/cancel`, { method: 'POST', cookie: cookie2, accountId: '2' })).status, 404);
  assert.deepEqual(await (await request('/ai/threads', { cookie: cookie2, accountId: '2' })).json(), { threads: [] });
  assert.equal((await request(`/ai/threads/${threadId}`, { cookie: cookie2, accountId: '2' })).status, 404);
  assert.equal((await request(`/ai/threads/${threadId}`, { method: 'DELETE', cookie: cookie2, accountId: '2' })).status, 404);
  // Account 2 cannot append a job into Account 1's thread.
  assert.equal((await request('/ai/jobs', {
    method: 'POST', cookie: cookie2, accountId: '2', body: { message: '越权提问', threadId },
  })).status, 404);

  // Attach SSE stream, read first delta, then disconnect like a backgrounded mobile tab.
  const abort1 = new AbortController();
  const stream1 = await request(`/ai/jobs/${jobId}/stream`, { cookie: cookie1, accountId: '1', signal: abort1.signal });
  assert.equal(stream1.status, 200);
  const reader1 = stream1.body.getReader();
  const dec = new TextDecoder();
  let seen = '';
  while (!seen.includes('第一段')) {
    const chunk = await reader1.read();
    if (chunk.done) break;
    seen += dec.decode(chunk.value, { stream: true });
  }
  const idMatch = [...seen.matchAll(/^id: (\d+)$/gm)].at(-1);
  assert.ok(idMatch);
  const lastSeq = Number(idMatch[1]);
  abort1.abort();

  // Model continues running and finishes while client is disconnected.
  allowSecondDelta.resolve();
  // Reconnect with ?after=lastSeq and receive missed delta + done without duplicating 第一段.
  const stream2 = await request(`/ai/jobs/${jobId}/stream?after=${lastSeq}`, { cookie: cookie1, accountId: '1' });
  assert.equal(stream2.status, 200);
  const rest = await stream2.text();
  assert.doesNotMatch(rest, /第一段/);
  assert.match(rest, /第二段[\s\S]+event: done/);

  const latest = await (await request('/ai/jobs/latest', { cookie: cookie1, accountId: '1' })).json();
  assert.equal(latest.job.jobId, jobId);
  assert.equal(latest.job.threadId, threadId);
  assert.equal(latest.job.status, 'done');
  assert.equal(latest.job.text, '第一段第二段');

  const threadsRes = await (await request('/ai/threads', { cookie: cookie1, accountId: '1' })).json();
  assert.equal(threadsRes.threads.length, 1);
  assert.equal(threadsRes.threads[0].id, threadId);
  assert.equal(threadsRes.threads[0].title, '本月预算？');
  assert.equal(threadsRes.threads[0].messageCount, 2);
  const detailRes = await (await request(`/ai/threads/${threadId}`, { cookie: cookie1, accountId: '1' })).json();
  assert.equal(detailRes.messages.length, 2);
  assert.equal(detailRes.messages[0].role, 'user');
  assert.equal(detailRes.messages[0].content, '本月预算？');
  assert.equal(detailRes.messages[1].role, 'assistant');
  assert.equal(detailRes.messages[1].content, '第一段第二段');

  // Explicit cancel aborts upstream and frees the active slot.
  const created2 = await (await request('/ai/jobs', {
    method: 'POST', cookie: cookie1, accountId: '1', body: { message: '现金流？', threadId },
  })).json();
  assert.equal(created2.threadId, threadId);
  assert.equal((await request('/ai/jobs', {
    method: 'POST', cookie: cookie1, accountId: '1', body: { message: '并发问题' },
  })).status, 429);
  assert.equal((await request(`/ai/jobs/${created2.jobId}/cancel`, {
    method: 'POST', cookie: cookie1, accountId: '1',
  })).status, 204);
  await secondJobCanceled.promise;

  // Deleting a thread requires matching Origin and removes it for the owner.
  assert.equal((await request(`/ai/threads/${threadId}`, {
    method: 'DELETE', cookie: cookie1, accountId: '1', requestOrigin: 'https://foreign.example.test',
  })).status, 403);
  assert.equal((await request(`/ai/threads/${threadId}`, {
    method: 'DELETE', cookie: cookie1, accountId: '1',
  })).status, 204);
  assert.equal((await request(`/ai/threads/${threadId}`, { cookie: cookie1, accountId: '1' })).status, 404);
  assert.deepEqual(await (await request('/ai/threads', { cookie: cookie1, accountId: '1' })).json(), { threads: [] });

  // Logout clears jobs for that session.
  assert.equal((await request('/logout', { method: 'POST', cookie: cookie1, accountId: '1' })).status, 204);
});

test('AI threads persist across database reopen, enforce invalid threadId validation, and isolate v1->v2 migration', async (t) => {
  const directory = mkdtempSync(join(tmpdir(), 'finance-ai-threads-'));
  const filename = join(directory, 'sync.sqlite3');
  let activeStore = null;
  let server = null;
  t.after(() => {
    server?.closeAllConnections();
    server?.close();
    activeStore?.close();
    rmSync(directory, { recursive: true, force: true });
  });

  // Create a schema v1 database directly and verify migration to v2 preserves existing ledger data.
  const v1 = new DatabaseSync(filename);
  v1.exec(`
    CREATE TABLE account (
      id INTEGER PRIMARY KEY,
      username TEXT NOT NULL COLLATE NOCASE UNIQUE,
      salt BLOB NOT NULL,
      digest BLOB NOT NULL
    );
    CREATE TABLE sessions (
      token_hash TEXT PRIMARY KEY,
      account_id INTEGER NOT NULL REFERENCES account(id),
      expires INTEGER NOT NULL
    ) WITHOUT ROWID;
    CREATE TABLE ledger (
      id INTEGER PRIMARY KEY REFERENCES account(id),
      revision INTEGER NOT NULL DEFAULT 0,
      snapshot TEXT
    );
    CREATE TABLE operations (
      account_id INTEGER NOT NULL REFERENCES account(id),
      id TEXT NOT NULL,
      fingerprint TEXT NOT NULL,
      revision INTEGER NOT NULL,
      PRIMARY KEY (account_id, id)
    ) WITHOUT ROWID;
    PRAGMA user_version = 1;
  `);
  const salt = Buffer.alloc(16, 2);
  const digest = scryptSync(password, salt, 32, { N: 131072, r: 8, p: 1, maxmem: 160 * 1024 * 1024 });
  v1.prepare('INSERT INTO account VALUES (1, ?, ?, ?)').run(username, salt, digest);
  v1.prepare('INSERT INTO ledger VALUES (1, 1, ?)').run(JSON.stringify(fixture));
  v1.close();

  activeStore = openStore(filename);
  const login = await activeStore.login(username, password);
  assert.equal(activeStore.readLedger(login.token, '1').revision, 1);

  const thread = activeStore.createAiThread('1', { title: '  本月   消费\n分析  ' + '🎯'.repeat(50) });
  assert.equal([...thread.title].length, 40);
  activeStore.appendAiTurn('1', thread.id, {
    question: '本月消费多少？',
    answer: '一共 16.5。',
    revision: 1,
    asOf: '2026-12-25',
  });
  activeStore.appendAiTurn('1', thread.id, {
    question: '讲个笑话',
    answer: '仅限理财。',
    refusalReason: 'off_topic',
    revision: 1,
    asOf: '2026-12-25',
  });
  activeStore.close();
  activeStore = null;

  const reopened = openStore(filename);
  activeStore = reopened;
  const threads = reopened.listAiThreads('1');
  assert.equal(threads.length, 1);
  assert.equal(threads[0].id, thread.id);
  assert.equal(threads[0].messageCount, 4);
  assert.deepEqual(reopened.listAiThreads('2'), []);
  const detail = reopened.readAiThread('1', thread.id);
  assert.equal(detail.messages.length, 4);
  assert.equal(detail.messages[3].refusalReason, 'off_topic');
  assert.equal(reopened.readAiThread('2', thread.id), null);
  assert.equal(reopened.deleteAiThread('2', thread.id), false);

  server = createSyncServer({ store: reopened, origin, aiProvider: {
    gate: async () => '{"allowed":true,"reason":"finance"}',
    async *stream() { yield { type: 'text', text: 'ok' }; },
  } });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const url = `http://127.0.0.1:${server.address().port}/api/sync/v1`;
  const req = (path, { method = 'GET', cookie, body } = {}) => {
    const headers = { Origin: origin, 'X-Finance-Account': '1' };
    if (cookie) headers.Cookie = cookie;
    if (body !== undefined) headers['Content-Type'] = 'application/json';
    return fetch(url + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  };
  const cookie = await signIn(req);
  assert.equal((await req('/ai/jobs', {
    method: 'POST', cookie, body: { message: 'hi', threadId: 'not-a-uuid' },
  })).status, 400);
  assert.equal((await req('/ai/threads?extra=1', { cookie })).status, 400);

  const check = new DatabaseSync(filename, { readOnly: true });
  try {
    assert.equal(check.prepare('PRAGMA user_version').get().user_version, 2);
    assert.deepEqual(check.prepare('PRAGMA foreign_key_check').all(), []);
  } finally {
    check.close();
  }
});

test('public health, session authentication, Origin enforcement and credential rotation', async (t) => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const request = await createHarness(t, store);
  assert.deepEqual(await (await request('/health')).json(), { status: 'ok' });
  assert.equal((await request('/ledger')).status, 401);
  const wrongOrigin = await request('/login', {
    method: 'POST', requestOrigin: 'https://foreign.example.test', body: { username, password },
  });
  assert.equal(wrongOrigin.status, 403);
  assert.equal(wrongOrigin.headers.get('access-control-allow-origin'), null);
  assert.equal((await request('/login', {
    method: 'POST', body: { username, password: 'another-long-password' },
  })).status, 401);
  const cookie = await signIn(request);
  const session = await request('/ledger', { cookie });
  assert.equal(session.headers.get('cache-control'), 'no-store');
  assert.deepEqual(await session.json(), { accountId: '1', username, revision: 0, snapshot: null });
  assert.equal((await request('/logout', {
    method: 'POST', cookie, requestOrigin: 'https://foreign.example.test',
  })).status, 403);
  const logout = await request('/logout', { method: 'POST', cookie });
  assert.equal(logout.status, 204);
  assert.match(logout.headers.get('set-cookie'), /Max-Age=0; Path=\/; HttpOnly; Secure; SameSite=Strict/);
  assert.equal((await request('/ledger', { cookie })).status, 401);
  const activeCookie = await signIn(request);
  await store.provision(username, 'rotated-test-password');
  assert.equal((await request('/ledger', { cookie: activeCookie })).status, 401);
});

test('compatible 0.10.1 ledger sync preserves conflicts and idempotency across sessions and database reopen', async (t) => {
  const directory = mkdtempSync(join(tmpdir(), 'finance-sync-test-'));
  const filename = join(directory, 'ledger.sqlite3');
  const store = openStore(filename);
  await store.provision(username, password);
  const request = await createHarness(t, store);
  t.after(() => rmSync(directory, { recursive: true, force: true }));
  const cookieA = await signIn(request, '192.0.2.1');
  const cookieB = await signIn(request, '192.0.2.2');
  const ledger = (cookie) => request('/ledger', { cookie });
  const write = (cookie, body) => request('/ledger', { method: 'PUT', cookie, body });
  const first = { baseRevision: 0, operationId: 'import-operation-001', snapshot: fixture };
  assert.equal((await write(null, first)).status, 401);
  assert.deepEqual(await (await write(cookieA, first)).json(), { revision: 1 });
  assert.deepEqual(await (await ledger(cookieB)).json(), { accountId: '1', username, revision: 1, snapshot: fixture });
  const revision = await request('/ledger/revision', { cookie: cookieB, accountId: '1' });
  assert.equal(revision.headers.get('cache-control'), 'no-store');
  assert.deepEqual(await revision.json(), { accountId: '1', username, revision: 1 });
  assert.equal((await request('/ledger/revision')).status, 401);
  assert.equal((await request('/ledger/revision', { cookie: cookieB, accountId: '2' })).status, 409);
  assert.deepEqual(await (await write(cookieA, first)).json(), { revision: 1 });
  const choose = (name) => ({ ...fixture, accounts: [{ ...account, name }] });
  const changeA = { baseRevision: 1, operationId: 'concurrent-update-a', snapshot: choose('Device A') };
  const changeB = { baseRevision: 1, operationId: 'concurrent-update-b', snapshot: choose('Device B') };
  const [writeA, writeB] = await Promise.all([write(cookieA, changeA), write(cookieB, changeB)]);
  assert.deepEqual([writeA.status, writeB.status].sort(), [200, 409]);
  const [winner, loser, conflict] = writeA.ok ? [changeA, changeB, writeB] : [changeB, changeA, writeA];
  assert.deepEqual(await conflict.json(), { error: 'revision_conflict', revision: 2 });
  const invalid = { ...winner, snapshot: loser.snapshot };
  assert.deepEqual(await (await write(cookieA, invalid)).json(), { error: 'operation_reused' });
  const reopened = openStore(filename);
  try {
    const token = cookieB.split('=', 2)[1];
    assert.deepEqual(reopened.readLedger(token), { accountId: '1', username, revision: 2, snapshot: winner.snapshot });
    assert.deepEqual(reopened.writeLedger(token, '1', winner), { revision: 2 });
  } finally {
    reopened.close();
  }
});

test('invalid payloads and repeated attempts do not modify a ledger', async (t) => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const request = await createHarness(t, store);
  const cookie = await signIn(request);
  const write = (body) => request('/ledger', { method: 'PUT', cookie, body });
  const body = { baseRevision: 0, operationId: 'reject-operation-001', snapshot: fixture };
  assert.equal((await request('/ledger', { method: 'PUT', cookie, rawBody: '{broken' })).status, 400);
  assert.equal(await request.oversizedStatus(cookie), 413);
  assert.equal((await write({ ...body, snapshot: { ...fixture, format_version: 99 } })).status, 400);
  assert.equal((await write({
    ...body, snapshot: { ...fixture, transactions: [{ ...fixture.transactions[0], account_id: 'missing' }] },
  })).status, 400);
  assert.equal((await write({ ...body, snapshot: { ...fixture, accounts: [account, account] } })).status, 400);
  assert.equal((await write({ ...body, snapshot: { ...fixture, meta: { value: 42 } } })).status, 400);
  const attempted = () => request('/login', {
    method: 'POST', clientIp: '192.0.2.123', body: { username, password: 'invalid-test-password' },
  });
  // Separate simultaneous expensive hashes from the per-IP attempt limit.
  for (let index = 0; index < 12; index++) assert.equal((await attempted()).status, 401);
  const limited = await attempted();
  assert.equal(limited.status, 429);
  assert.equal(limited.headers.get('retry-after'), '600');
  assert.deepEqual(await (await request('/ledger', { cookie })).json(), {
    accountId: '1', username, revision: 0, snapshot: null,
  });
});

test('CLI provisions via stdin and creates a consistent, non-overwriting SQLite backup', async (t) => {
  const directory = mkdtempSync(join(tmpdir(), 'finance-sync-cli-test-'));
  t.after(() => rmSync(directory, { recursive: true, force: true }));
  const env = { ...process.env, FINANCE_SYNC_DB: join(directory, 'live.sqlite3') };
  const run = (script, args, input) => spawnSync(process.execPath, [
    fileURLToPath(new URL(script, import.meta.url)), ...args,
  ], { env, input, encoding: 'utf8' });
  const provision = run('./provision.mjs', [username], password + '\n');
  assert.equal(provision.status, 0, provision.stderr);
  assert.doesNotMatch(provision.stdout, /synthetic-test-password/);
  const store = openStore(env.FINANCE_SYNC_DB);
  try {
    const { token } = await store.login(username, password);
    assert.ok(token);
    store.writeLedger(token, '1', { baseRevision: 0, operationId: 'backup-fixture-write', snapshot: fixture });
    const output = join(directory, 'backups', 'snapshot.sqlite3');
    const result = run('./backup.mjs', [output]);
    assert.equal(result.status, 0, result.stderr);
    const copy = new DatabaseSync(output, { readOnly: true });
    try {
      const saved = copy.prepare('SELECT revision, snapshot FROM ledger').get();
      assert.equal(saved.revision, 1);
      assert.deepEqual(JSON.parse(saved.snapshot), fixture);
    } finally {
      copy.close();
    }
    assert.equal(run('./backup.mjs', [output]).status, 1);
    assert.deepEqual(store.readLedger(token), { accountId: '1', username, revision: 1, snapshot: fixture });
  } finally {
    store.close();
  }
});

test('public registration creates isolated sessions and ledgers and rejects stale tab credentials', async (t) => {
  const store = openStore(':memory:', { maxAccounts: 2 });
  const request = await createHarness(t, store);
  const register = (name, options = {}) => request('/register', {
    method: 'POST', body: { username: name, password }, ...options,
  });
  assert.equal((await register(username, { requestOrigin: 'https://foreign.example.test' })).status, 403);
  assert.equal((await register('invalid username')).status, 400);

  const registrations = await Promise.all([register(username.toUpperCase()), register(username)]);
  assert.deepEqual(registrations.map((response) => response.status).sort(), [204, 409]);
  const created = registrations.find((response) => response.ok);
  const duplicate = registrations.find((response) => !response.ok);
  assert.deepEqual(await duplicate.json(), { error: 'username_taken' });
  assert.equal(duplicate.headers.get('set-cookie'), null);
  const cookieA = created.headers.get('set-cookie').split(';', 1)[0];

  const secondName = 'second-owner';
  const second = await register(secondName);
  assert.equal(second.status, 204);
  const cookieB = second.headers.get('set-cookie').split(';', 1)[0];
  assert.notEqual(cookieA, cookieB);

  const read = async (cookie, accountId) => request('/ledger', { cookie, accountId });
  const a = await (await read(cookieA)).json();
  const b = await (await read(cookieB)).json();
  assert.equal(a.username.toLowerCase(), username);
  assert.equal(b.username, secondName);
  assert.notEqual(a.accountId, b.accountId);
  assert.equal(a.snapshot, null);
  assert.equal(b.snapshot, null);
  assert.equal(a.revision, 0);
  assert.equal(b.revision, 0);

  const put = (cookie, accountId, body) => request('/ledger', { method: 'PUT', cookie, accountId, body });
  const change = { baseRevision: 0, operationId: 'shared-operation-id', snapshot: fixture };
  for (const [cookie, accountId] of [[cookieB, a.accountId], [cookieA, null]]) {
    const stale = await put(cookie, accountId, change);
    assert.equal(stale.status, 409);
    assert.deepEqual(await stale.json(), { error: 'account_changed' });
  }
  const staleRead = await read(cookieB, a.accountId);
  assert.equal(staleRead.status, 409);
  assert.deepEqual(await staleRead.json(), { error: 'account_changed' });
  const staleLogout = await request('/logout', { method: 'POST', cookie: cookieB, accountId: a.accountId });
  assert.equal(staleLogout.status, 409);
  assert.equal(staleLogout.headers.get('set-cookie'), null);
  const mismatchedRenewal = await request('/login', {
    method: 'POST', accountId: a.accountId, body: { username: secondName, password },
  });
  assert.equal(mismatchedRenewal.status, 409);
  assert.deepEqual(await mismatchedRenewal.json(), { error: 'account_changed' });
  assert.equal(mismatchedRenewal.headers.get('set-cookie'), null);

  assert.deepEqual(await (await put(cookieA, a.accountId, change)).json(), { revision: 1 });
  assert.equal((await (await read(cookieB)).json()).snapshot, null);
  const secondSnapshot = { ...fixture, accounts: [{ ...account, name: 'Private for second owner' }] };
  assert.deepEqual(await (await put(cookieB, b.accountId, {
    ...change, snapshot: secondSnapshot,
  })).json(), { revision: 1 });
  assert.deepEqual((await (await read(cookieA)).json()).snapshot, fixture);
  assert.deepEqual((await (await read(cookieB)).json()).snapshot, secondSnapshot);

  const capacity = await register('third-owner');
  assert.equal(capacity.status, 503);
  assert.deepEqual(await capacity.json(), { error: 'registration_unavailable' });
  const rateLimited = await register('bounded-registration-attempt');
  assert.equal(rateLimited.status, 429);
  assert.deepEqual(await rateLimited.json(), { error: 'too_many_registration_attempts' });
  await store.provision(username, 'new-owner-only-password');
  assert.equal((await read(cookieA)).status, 401);
  assert.equal((await read(cookieB)).status, 200);
});

function createLegacyStore(filename) {
  const legacy = new DatabaseSync(filename);
  legacy.exec(`
    CREATE TABLE account (
      id INTEGER PRIMARY KEY CHECK (id = 1), username TEXT NOT NULL, salt BLOB NOT NULL, digest BLOB NOT NULL
    );
    CREATE TABLE sessions (token_hash TEXT PRIMARY KEY, expires INTEGER NOT NULL) WITHOUT ROWID;
    CREATE TABLE ledger (
      id INTEGER PRIMARY KEY CHECK (id = 1), revision INTEGER NOT NULL, snapshot TEXT
    );
    INSERT INTO ledger (id, revision) VALUES (1, 0);
    CREATE TABLE operations (
      id TEXT PRIMARY KEY, fingerprint TEXT NOT NULL, revision INTEGER NOT NULL
    ) WITHOUT ROWID;
  `);
  return legacy;
}

test('legacy sync store migrates existing credentials, sessions, ledger and operation replay atomically', async (t) => {
  const directory = mkdtempSync(join(tmpdir(), 'finance-sync-migration-'));
  t.after(() => rmSync(directory, { recursive: true, force: true }));
  const filename = join(directory, 'legacy.sqlite3');
  const legacy = createLegacyStore(filename);
  const salt = Buffer.alloc(16, 1);
  const digest = scryptSync(password, salt, 32, { N: 131072, r: 8, p: 1, maxmem: 160 * 1024 * 1024 });
  const token = 'migrated-synthetic-session-token';
  const operationId = 'migrated-operation-id';
  const snapshot = JSON.stringify(fixture);
  const sha256 = (value) => createHash('sha256').update(value).digest('hex');
  legacy.prepare('INSERT INTO account VALUES (1, ?, ?, ?)').run(username, salt, digest);
  legacy.prepare('INSERT INTO sessions VALUES (?, ?)').run(sha256(token), Math.floor(Date.now() / 1000) + 3600);
  legacy.prepare('UPDATE ledger SET revision = 1, snapshot = ? WHERE id = 1').run(snapshot);
  legacy.prepare('INSERT INTO operations VALUES (?, ?, 1)').run(operationId, sha256('0:' + snapshot));
  legacy.close();

  const migrated = openStore(filename);
  try {
    assert.deepEqual(migrated.readLedger(token), { accountId: '1', username, revision: 1, snapshot: fixture });
    assert.deepEqual(migrated.writeLedger(token, '1', { baseRevision: 0, operationId, snapshot: fixture }), {
      revision: 1,
    });
    const loggedIn = await migrated.login(username.toUpperCase(), password);
    assert.ok(loggedIn.token);
    assert.equal(migrated.readLedger(loggedIn.token).revision, 1);
    const registered = await migrated.register('new-after-migration', password);
    assert.deepEqual(migrated.readLedger(registered.token), {
      accountId: '2', username: 'new-after-migration', revision: 0, snapshot: null,
    });
  } finally {
    migrated.close();
  }
  const inspection = new DatabaseSync(filename, { readOnly: true });
  try {
    assert.equal(inspection.prepare('PRAGMA user_version').get().user_version, 2);
    assert.deepEqual(inspection.prepare('PRAGMA foreign_key_check').all(), []);
    assert.equal(inspection.prepare("SELECT count(*) AS n FROM sqlite_schema WHERE name LIKE 'legacy_%'").get().n, 0);
  } finally {
    inspection.close();
  }
});

test('unclaimed legacy store can register its first user and a failed migration preserves original data', async (t) => {
  const directory = mkdtempSync(join(tmpdir(), 'finance-sync-empty-migration-'));
  t.after(() => rmSync(directory, { recursive: true, force: true }));
  const emptyPath = join(directory, 'empty.sqlite3');
  createLegacyStore(emptyPath).close();
  const empty = openStore(emptyPath);
  try {
    const { token } = await empty.register(username, password);
    assert.deepEqual(empty.readLedger(token), { accountId: '1', username, revision: 0, snapshot: null });
  } finally {
    empty.close();
  }

  const invalidPath = join(directory, 'invalid.sqlite3');
  const invalid = createLegacyStore(invalidPath);
  const payload = JSON.stringify(fixture);
  invalid.prepare('UPDATE ledger SET revision = 1, snapshot = ? WHERE id = 1').run(payload);
  invalid.close();
  assert.throws(() => openStore(invalidPath), /no account/);
  const unchanged = new DatabaseSync(invalidPath, { readOnly: true });
  try {
    assert.equal(unchanged.prepare('PRAGMA user_version').get().user_version, 0);
    assert.equal(unchanged.prepare('SELECT snapshot FROM ledger WHERE id=1').get().snapshot, payload);
    assert.equal(unchanged.prepare("SELECT count(*) AS n FROM sqlite_schema WHERE name LIKE 'legacy_%'").get().n, 0);
  } finally {
    unchanged.close();
  }
});

test('snapshot validation rejects invalid budget months, duplicate budget pairs, and non-positive intervals', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  assert.equal(validSnapshot(fixture), true);

  assert.equal(validSnapshot({
    ...fixture,
    budgets: [{ id: 'bad-month', category_id: 'groceries', month_key: '2026-13', amount: 90 }],
  }), false);

  assert.equal(validSnapshot({
    ...fixture,
    budgets: [
      { id: 'b1', category_id: 'groceries', month_key: '2026-11', amount: 90 },
      { id: 'b2', category_id: 'groceries', month_key: '2026-11', amount: 120 },
    ],
  }), false);

  assert.equal(validSnapshot({
    ...fixture,
    recurring_transaction_rules: [{
      ...fixture.recurring_transaction_rules[0],
      interval_months: 0,
    }],
  }), false);
});

test('snapshot requires a same-type acyclic category forest, including archived branches', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  const parent = { id: 'p', type: 'expense', name: 'Parent', is_archived: true };
  const child = { id: 'c', type: 'expense', name: 'Child', parent_id: 'p' };
  const valid = (rows) => validSnapshot({ ...fixture, categories: [...fixture.categories, ...rows] });
  assert.equal(valid([child, parent]), true);
  assert.equal(valid([{ ...child, type: 'income' }, parent]), false);
  assert.equal(valid([{ ...parent, parent_id: 'c' }, child]), false);
  assert.equal(valid([{ ...parent, parent_id: 'p' }]), false);
});

test('v3 validates loan identities, explicit zero principal and both monetary units on rows and presets', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  const loan = { ...account, id: 'loan', account_type: 'loan', report_group: 'credit' };
  const foreign = { ...account, id: 'usd', currency: 'USD' };
  const row = { id: 'payment', type: 'transfer', account_id: account.id, to_account_id: loan.id,
    amount: 110, currency: 'MYR', to_currency: 'MYR', to_amount: 100, loan_installment_number: 1,
    transaction_date: '2026-11-23', start_date: '2026-11-23', description: 'new memo' };
  const ledger = { ...fixture, meta: { loan_installment_semantics: 'explicit_v1' }, accounts: [account, foreign, loan] };
  assert.equal(validSnapshot({ ...ledger, meta: { loan_installment_semantics: 'unrecognized' } }), false);
  for (const section of ['transactions', 'transaction_templates', 'recurring_transaction_rules']) {
    const accepts = (change) => validSnapshot({ ...ledger, [section]: [{ ...row, ...change }] });
    for (const change of [
      {}, { to_amount: 0 }, { amount: -110, to_amount: -100 }, { amount: -.01, to_amount: 0 },
      { account_id: foreign.id, amount: 25, currency: 'USD', loan_payment_amount: 110 },
      { loan_installment_number: null, to_amount: null },
    ]) assert.equal(accepts(change), true, section + JSON.stringify(change));
    for (const change of [
      { amount: 0 }, { to_amount: -10 }, { to_amount: 111 }, { amount: -110, to_amount: 100 },
      { amount: .004, to_amount: 0 }, { amount: 1e307 }, { to_amount: .004 },
      { account_id: foreign.id, currency: 'USD', loan_payment_amount: 111.004 },
      { loan_installment_number: 0 }, { loan_installment_number: 1.5 },
      { to_account_id: foreign.id }, { type: 'income' }, { account_id: loan.id }, { to_amount: null },
      { loan_payment_amount: 120 }, { loan_installment_number: null, loan_payment_amount: 110 },
      { account_id: foreign.id, currency: 'USD' }, { account_id: foreign.id, currency: 'MYR' },
      { account_id: foreign.id, currency: 'USD', loan_payment_amount: -110 },
    ]) assert.equal(accepts(change), false, section + JSON.stringify(change));
  }
  const legacyPart = { ...row, to_amount: 110, loan_installment_number: null, legacy_loan_id: loan.id, legacy_loan_part_number: 1 };
  assert.equal(validSnapshot({ ...ledger, transactions: [legacyPart] }), true);
  assert.equal(validSnapshot({ ...ledger, transactions: [{ ...legacyPart, legacy_loan_id: foreign.id }] }), false);
  assert.equal(validSnapshot({ ...ledger, transactions: [{ ...legacyPart, account_id: foreign.id }] }), false);
  assert.equal(validSnapshot({ ...ledger, transactions: [{ ...legacyPart, to_amount: 100 }] }), false);
  assert.equal(validSnapshot({ ...ledger, transactions: [{ ...legacyPart, amount: .004, to_amount: null }] }), false);
  assert.equal(validSnapshot({ ...ledger, transaction_templates: [legacyPart] }), false);
  assert.equal(validSnapshot({ ...ledger, accounts: [account, { ...loan, loan_start_date: '2026-04-25',
    loan_tracking_start_date: '2026-04-24' }] }), false);
});

test('card posting dates are real local days on source-card transactions only', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  const source = { ...account, id: 'uob', account_type: 'creditCard', report_group: 'credit' };
  const row = { ...fixture.transactions[0], account_id: source.id,
    transaction_date: '2024-02-28T23:59:59.999-05:00' };
  const ledger = { ...fixture, accounts: [...fixture.accounts, source], transactions: [row] };
  const valid = (overrides) => validSnapshot({ ...ledger, transactions: [{ ...row, ...overrides }] });
  assert.equal(validSnapshot(fixture), true);
  for (const day of [null, '2024-02-28', '2024-02-29', '2024-03-01']) {
    assert.equal(valid({ card_posting_date: day }), true);
  }
  for (const day of ['2024-02-27', '2024-02-30', '2025-02-29', '2024-13-01',
    '2024-02-00', '2024-3-01', '2024-03-01T00:00:00Z', '2024-03-01\n', 20240301, '']) {
    assert.equal(valid({ card_posting_date: day }), false, JSON.stringify(day));
  }
  assert.equal(valid({ type: 'transfer', to_account_id: account.id, card_posting_date: '2024-02-29' }), true);
  assert.equal(valid({ type: 'transfer', account_id: account.id, to_account_id: source.id,
    card_posting_date: '2024-02-29' }), false);
  for (const section of ['transaction_templates', 'recurring_transaction_rules']) {
    assert.equal(validSnapshot({ ...ledger, [section]: [{ ...fixture[section][0],
      account_id: source.id, card_posting_date: '2026-11-26' }] }), false);
  }
  assert.equal(validSnapshot({ ...ledger, meta: { 'credit_card_posting_dates/transactions': '{}' } }), false);
  assert.equal(validSnapshot({ ...ledger, meta: { 'credit_card_posting_dates/other': '{}' } }), false);
});

test('sync preserves the source posting day and rejects an invalid update without advancing the ledger', async (t) => {
  const store = openStore(':memory:');
  await store.provision(username, password);
  const request = await createHarness(t, store);
  const cookie = await signIn(request);
  const source = { ...account, id: 'uob', account_type: 'creditCard', report_group: 'credit' };
  const target = { ...source, id: 'laz' };
  const payment = { id: 'credit-payment', type: 'transfer', account_id: source.id, to_account_id: target.id,
    amount: 241.94, currency: 'MYR', transaction_date: '2026-11-25T23:58:00', card_posting_date: '2026-11-26' };
  const ledger = { ...fixture, accounts: [account, source, target], transactions: [payment] };
  const write = (baseRevision, operationId, snapshot) =>
    request('/ledger', { method: 'PUT', cookie, body: { baseRevision, operationId, snapshot } });
  assert.equal((await write(0, 'posting-roundtrip-write', ledger)).status, 200);
  const invalid = { ...ledger, transactions: [{ ...payment, card_posting_date: '2026-11-24' }] };
  assert.equal((await write(1, 'posting-invalid-change', invalid)).status, 400);
  const stored = await (await request('/ledger', { cookie })).json();
  assert.equal(stored.revision, 1);
  assert.deepEqual(stored.snapshot, ledger);
});

test('currency quotes use finite positive rates and preserve historical units', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  const withRates = (rates) => ({ ...fixture, meta: { exchange_rates_to_base_json: JSON.stringify(rates) } });
  assert.equal(validSnapshot(withRates({ EUR: '1.075', MYR: .25 })), true);
  for (const invalid of [0, -1, 'Infinity', 'NaN', '', null, false, {}]) {
    assert.equal(validSnapshot(withRates({ EUR: invalid })), false);
  }
  assert.equal(validSnapshot(withRates({ EUR: 1.1, eur: 1.2 })), false);
});

test('retained recurrence identity metadata survives a v3 sync round trip', async () => {
  const { validSnapshot } = await import('./snapshot.mjs');
  const valid = (history) => validSnapshot({ ...fixture,
    meta: { 'retired-recurring-rule/Rent': history } });
  assert.equal(valid(JSON.stringify({ id: 'r', months: ['2026-05'] })), true);
  assert.equal(validSnapshot({ ...fixture, meta: { 'recurring-occurrence/r/x': '2026-05' } }), true);
  assert.equal(validSnapshot({ ...fixture, meta: { 'recurring-occurrence/r/x': '2026-15' } }), false);
  for (const raw of ['{', 'null', '{"id":"r","months":[42]}', '{"id":"r","months":["2026-15"]}']) {
    assert.equal(valid(raw), false);
  }
});
