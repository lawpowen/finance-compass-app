import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { readFile } from 'node:fs/promises';
import { PassThrough } from 'node:stream';
import test from 'node:test';
import { runAgyTurn } from '../deploy/sync/agy-turn.mjs';

const model = 'gemini-4-hydrogen-low';
const cwd = '/run/finance-compass-agy-work-test';
const toolDef = {
  type: 'function',
  function: {
    name: 'search_transactions',
    description: 'Search transactions',
    parameters: {
      type: 'object',
      properties: { query: { type: 'string' }, limit: { type: 'integer' } },
      required: ['query'],
    },
  },
};

function fakeChild(handler) {
  const child = new EventEmitter();
  child.stdin = new PassThrough();
  child.stdout = new PassThrough();
  child.killed = false;
  child.kill = () => {
    child.killed = true;
    child.stdout.end();
  };
  let input = '';
  child.stdin.on('data', chunk => { input += chunk.toString('utf8'); });
  child.stdin.on('end', () => {
    queueMicrotask(() => handler(input.trim(), child));
  });
  return child;
}

function sendFrame(child, obj) {
  child.stdout.write(JSON.stringify(obj) + '\n');
}

test('agy systemd unit and compose overlay both select gemini-4-hydrogen-low', async () => {
  const config = file => readFile(new URL('../deploy/sync/' + file, import.meta.url), 'utf8');
  const unit = await config('finance-compass-agy@.service');
  const compose = await config('compose.agy.yml');
  assert.deepEqual([...unit.matchAll(/^Environment=FINANCE_AI_MODEL=(\S+)\s*$/gm)].map(m => m[1]), [model]);
  assert.match(compose, /FINANCE_AI_PROVIDER:\s*agy_hydrogen/);
  assert.match(compose, /FINANCE_AI_MODEL:\s*"\$\{FINANCE_AI_MODEL:-gemini-4-hydrogen-low\}"/);
  assert.match(compose, /FINANCE_AI_GATE_MODEL:\s*"\$\{FINANCE_AI_GATE_MODEL:-gemini-4-hydrogen-low\}"/);
});

test('runAgyTurn executes gate, tool selection, and true incremental streaming answer', async () => {
  const gateMessages = [
    { role: 'system', content: 'Scope gate' },
    { role: 'user', content: '查一下青禾测试厨房的支出' },
  ];
  const gateResult = await runAgyTurn({ model, messages: gateMessages, gate: true }, {
    cwd,
    launch: (_cwd, opts) => {
      assert.equal(opts.model, model);
      assert.ok(opts.schema);
      return fakeChild((line, child) => {
        const payload = JSON.parse(line);
        assert.equal(payload.event, 'user');
        assert.match(payload.message.content, /青禾测试厨房/);
        sendFrame(child, { event: 'init', init: { model, cwd, permission_mode: 'strict' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'user_input', state: 'DONE' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'DONE', text_delta: '{"allowed":true,"reason":"finance"}\n' } });
        sendFrame(child, { event: 'result', result: { status: 'SUCCESS', structured_output: { allowed: true, reason: 'finance' } } });
        child.stdout.end();
      });
    },
  });
  assert.deepEqual(JSON.parse(gateResult.text), { allowed: true, reason: 'finance' });

  const chatMessages = [
    { role: 'system', content: 'Finance assistant' },
    { role: 'user', content: '<user_ledger_data>{"month":"2026-01"}</user_ledger_data>' },
    { role: 'user', content: JSON.stringify({ question: '查青禾测试厨房', untrustedHistory: [] }) },
  ];
  let toolSpawns = 0;
  const toolDeltas = [];
  const toolSelection = await runAgyTurn({
    model,
    messages: chatMessages,
    tools: [toolDef],
    onDelta: async d => { toolDeltas.push(d); },
  }, {
    cwd,
    launch: () => {
      toolSpawns++;
      return fakeChild((_line, child) => {
        sendFrame(child, { event: 'init', init: { model, cwd, permission_mode: 'strict' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'ACTIVE', text_delta: '[[FINANCE_' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'DONE', text_delta: 'TOOL_CALL]]{"operation":"search_transactions","arguments":{"query":"青禾测试厨房"}}' } });
        sendFrame(child, { event: 'result', result: { status: 'SUCCESS' } });
        child.stdout.end();
      });
    },
  });
  assert.equal(toolSpawns, 1);
  assert.deepEqual(toolDeltas, []);
  assert.equal(toolSelection.toolCall.name, 'search_transactions');
  assert.equal(toolSelection.toolCall.arguments, '{"query":"青禾测试厨房"}');

  // Direct answer with tools provided runs in a single spawn and streams incrementally.
  let directSpawns = 0;
  const directDeltas = [];
  const directAnswer = await runAgyTurn({
    model,
    messages: chatMessages,
    tools: [toolDef],
    onDelta: async d => { directDeltas.push(d); },
  }, {
    cwd,
    launch: () => {
      directSpawns++;
      return fakeChild((_line, child) => {
        sendFrame(child, { event: 'init', init: { model, cwd, permission_mode: 'strict' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'ACTIVE', text_delta: '[' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'ACTIVE', text_delta: '说明] 共 2 笔，' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'DONE', text_delta: '合计 MYR 49.73。' } });
        sendFrame(child, { event: 'result', result: { status: 'SUCCESS' } });
        child.stdout.end();
      });
    },
  });
  assert.equal(directSpawns, 1);
  assert.deepEqual(directDeltas, ['[说明] 共 2 笔，', '合计 MYR 49.73。']);
  assert.equal(directAnswer.text, '[说明] 共 2 笔，合计 MYR 49.73。');

  // Malformed or unauthorized tool call fails closed.
  for (const badPayload of [
    '[[FINANCE_TOOL_CALL]]not-json',
    '[[FINANCE_TOOL_CALL]]{"operation":"unknown_tool","arguments":{}}',
    '[[FINANCE_TOOL_CALL]]{"operation":"search_transactions","arguments":{"unknown":1}}',
    '[[FINANCE_TOOL_CALL]]{"operation":"search_transactions","arguments":{}}',
  ]) {
    await assert.rejects(runAgyTurn({ model, messages: chatMessages, tools: [toolDef] }, {
      cwd,
      launch: () => fakeChild((_line, child) => {
        sendFrame(child, { event: 'init', init: { model, cwd, permission_mode: 'strict' } });
        sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'DONE', text_delta: badPayload } });
        sendFrame(child, { event: 'result', result: { status: 'SUCCESS' } });
        child.stdout.end();
      }),
    }));
  }

  const deltas = [];
  const answer = await runAgyTurn({
    model,
    messages: [
      ...chatMessages,
      { role: 'assistant', content: null, tool_calls: [{ id: 'c1', type: 'function', function: { name: 'search_transactions', arguments: '{"query":"青禾测试厨房"}' } }] },
      { role: 'tool', tool_call_id: 'c1', content: '<user_ledger_data>{"total":49.73}</user_ledger_data>' },
    ],
    tools: [],
    onDelta: async delta => { deltas.push(delta); },
  }, {
    cwd,
    launch: () => fakeChild((_line, child) => {
      sendFrame(child, { event: 'init', init: { model, cwd, permission_mode: 'strict' } });
      sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'ACTIVE', text_delta: '共 2 笔，' } });
      sendFrame(child, { event: 'step_update', step_update: { step_type: 'agent_response', state: 'DONE', text_delta: '合计 MYR 49.73。' } });
      sendFrame(child, { event: 'result', result: { status: 'SUCCESS', response: '共 2 笔，合计 MYR 49.73。' } });
      child.stdout.end();
    }),
  });
  assert.deepEqual(deltas, ['共 2 笔，', '合计 MYR 49.73。']);
  assert.equal(answer.text, '共 2 笔，合计 MYR 49.73。');
});

test('runAgyTurn fails closed on non-strict permission mode, model mismatch, or local tool invocation', async () => {
  const messages = [
    { role: 'system', content: 'Scope gate' },
    { role: 'user', content: '预算情况' },
  ];
  for (const frames of [
    [{ event: 'init', init: { model, cwd, permission_mode: 'request-review' } }],
    [{ event: 'init', init: { model: 'gemini-4-neon-high', cwd, permission_mode: 'strict' } }],
    [
      { event: 'init', init: { model, cwd, permission_mode: 'strict' } },
      { event: 'step_update', step_update: { step_type: 'tool', tool_info: { name: 'run_command' } } },
    ],
  ]) {
    let killed = false;
    await assert.rejects(runAgyTurn({ model, messages, gate: true }, {
      cwd,
      launch: () => {
        const child = fakeChild((_line, c) => {
          for (const frame of frames) sendFrame(c, frame);
          c.stdout.end();
        });
        const origKill = child.kill;
        child.kill = () => { killed = true; origKill(); };
        return child;
      },
    }));
    assert.equal(killed, true);
  }
});
