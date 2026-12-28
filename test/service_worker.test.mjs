import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const workerSource = readFileSync(
  new URL('../web/service-worker.js', import.meta.url),
  'utf8',
);

function parseCoreEntries(source) {
  const match = source.match(/const CORE = \[([\s\S]*?)\];/);
  assert.ok(match, 'CORE list must exist in web/service-worker.js');
  return [...match[1].matchAll(/'(\.\/[^']*)'/g)].map((m) => m[1]);
}

function makeResponse(body, status = 200) {
  const text = typeof body === 'string' ? body : JSON.stringify(body);
  return {
    ok: status >= 200 && status < 300,
    status,
    type: 'basic',
    headers: new Map(),
    text: async () => text,
    json: async () => JSON.parse(text),
    clone() {
      return makeResponse(text, status);
    },
  };
}

class MemoryCache {
  constructor() {
    this.store = new Map();
  }
  async match(req) {
    const key = typeof req === 'string' ? req : req.url;
    return this.store.get(key);
  }
  async put(req, res) {
    const key = typeof req === 'string' ? req : req.url;
    this.store.set(key, res);
  }
  async add(req) {
    throw new Error(`Unexpected fallback cache.add for ${typeof req === 'string' ? req : req.url}`);
  }
}

function createWorkerHarness({ initialCaches = {}, network }) {
  const cacheMap = new Map(
    Object.entries(initialCaches).map(([name, entries]) => {
      const cache = new MemoryCache();
      for (const [k, v] of Object.entries(entries)) {
        cache.store.set(k, makeResponse(v));
      }
      return [name, cache];
    }),
  );
  const fetched = [];
  const listeners = new Map();
  let skipWaitingCalls = 0;

  const caches = {
    async keys() {
      return [...cacheMap.keys()];
    },
    async open(name) {
      if (!cacheMap.has(name)) cacheMap.set(name, new MemoryCache());
      return cacheMap.get(name);
    },
    async delete(name) {
      return cacheMap.delete(name);
    },
  };

  class MockRequest {
    constructor(url, opts = {}) {
      this.url = url;
      this.cache = opts.cache ?? 'default';
    }
  }

  const fetch = async (req) => {
    const url = typeof req === 'string' ? req : req.url;
    const cacheMode = typeof req === 'string' ? 'default' : req.cache;
    fetched.push({ url, cacheMode });
    return network(url, cacheMode);
  };

  const self = {
    location: { origin: 'https://example.test' },
    registration: { scope: 'https://example.test/' },
    addEventListener(type, fn) {
      listeners.set(type, fn);
    },
    async skipWaiting() {
      skipWaitingCalls++;
    },
    clients: {
      async claim() {},
      async matchAll() {
        return [];
      },
    },
  };

  runInNewContext(workerSource, {
    self,
    caches,
    fetch,
    Request: MockRequest,
    URL,
    Promise,
    Object,
    Error,
  });

  async function runInstall() {
    let settled;
    listeners.get('install')({
      waitUntil(promise) {
        settled = promise;
      },
    });
    await settled;
  }

  return {
    cacheMap,
    fetched,
    runInstall,
    skipWaitingCalls: () => skipWaitingCalls,
  };
}

const CORE_ENTRIES = parseCoreEntries(workerSource);
const CACHE_NAME = workerSource.match(/const CACHE_NAME = '([^']+)'/)[1];

test('CORE omits unused skwasm and wimp runtimes while keeping CanvasKit engines', () => {
  for (const dead of [
    './canvaskit/skwasm.js',
    './canvaskit/skwasm.wasm',
    './canvaskit/skwasm_heavy.js',
    './canvaskit/skwasm_heavy.wasm',
    './canvaskit/wimp.js',
    './canvaskit/wimp.wasm',
  ]) {
    assert.equal(CORE_ENTRIES.includes(dead), false, `${dead} should not be in CORE`);
  }
  for (const required of [
    './main.dart.js',
    './sqlite3.wasm',
    './canvaskit/canvaskit.js',
    './canvaskit/canvaskit.wasm',
    './canvaskit/chromium/canvaskit.js',
    './canvaskit/chromium/canvaskit.wasm',
    './assets/assets/fonts/MiSans-Regular.ttf',
  ]) {
    assert.equal(CORE_ENTRIES.includes(required), true, `${required} must remain in CORE`);
  }
});

test('incremental upgrade reuses unchanged CORE assets and fonts without fetching them', async () => {
  const oldManifest = Object.fromEntries(
    CORE_ENTRIES.map((path) => [path, `hash-${path}`]),
  );
  const newManifest = {
    ...oldManifest,
    './main.dart.js': 'hash-main-v2',
    './version.json': 'hash-version-v2',
  };
  const fontIndexText = [
    'aaa111  roboto/v30/font-a.woff2',
    'bbb222  notosanssc/v36/font-b.woff2',
  ].join('\n');

  const oldEntries = {
    './precache-hashes.json': JSON.stringify(oldManifest),
    './fonts/roboto/v30/font-a.woff2': 'old-font-a',
    './fonts/notosanssc/v36/font-b.woff2': 'old-font-b',
  };
  for (const path of CORE_ENTRIES) {
    oldEntries[path] = path === './fonts/SHA256SUMS' ? fontIndexText : `cached:${path}`;
  }

  const harness = createWorkerHarness({
    initialCaches: {
      'finance-compass-shell-consent-v0.10.1-prev': oldEntries,
    },
    network: async (url) => {
      if (url === './precache-hashes.json') return makeResponse(newManifest);
      return makeResponse(`fresh:${url}`);
    },
  });

  await harness.runInstall();

  const fetchedUrls = harness.fetched.map((item) => item.url).sort();
  assert.deepEqual(fetchedUrls, [
    './main.dart.js',
    './precache-hashes.json',
    './service-worker.js',
    './version.json',
  ]);
  assert.equal(harness.skipWaitingCalls(), 0);

  const newCache = harness.cacheMap.get(CACHE_NAME);
  assert.equal(await (await newCache.match('./main.dart.js')).text(), 'fresh:./main.dart.js');
  assert.equal(await (await newCache.match('./version.json')).text(), 'fresh:./version.json');
  assert.equal(
    await (await newCache.match('./assets/assets/fonts/MiSans-Regular.ttf')).text(),
    'cached:./assets/assets/fonts/MiSans-Regular.ttf',
  );
  assert.equal(
    await (await newCache.match('./canvaskit/canvaskit.wasm')).text(),
    'cached:./canvaskit/canvaskit.wasm',
  );
  assert.equal(
    await (await newCache.match('./fonts/roboto/v30/font-a.woff2')).text(),
    'old-font-a',
  );
});

test('changed font checksum or missing legacy manifest triggers targeted fresh fetches', async () => {
  const newManifest = Object.fromEntries(
    CORE_ENTRIES.map((path) => [path, `hash-new-${path}`]),
  );
  const oldFontIndex = 'aaa111  roboto/v30/font-a.woff2\nbbb222  notosanssc/v36/font-b.woff2\n';
  const newFontIndex = 'aaa111  roboto/v30/font-a.woff2\nccc333  notosanssc/v36/font-b.woff2\n';

  const harness = createWorkerHarness({
    initialCaches: {
      'finance-compass-shell-consent-v0.10.1-sync44': {
        './fonts/SHA256SUMS': oldFontIndex,
        './fonts/roboto/v30/font-a.woff2': 'old-font-a',
        './fonts/notosanssc/v36/font-b.woff2': 'stale-font-b',
      },
    },
    network: async (url) => {
      if (url === './precache-hashes.json') return makeResponse(newManifest);
      if (url === './fonts/SHA256SUMS') return makeResponse(newFontIndex);
      return makeResponse(`fresh:${url}`);
    },
  });

  await harness.runInstall();

  const fetchedSet = new Set(harness.fetched.map((item) => item.url));
  assert.equal(fetchedSet.has('./fonts/roboto/v30/font-a.woff2'), false);
  assert.equal(fetchedSet.has('./fonts/notosanssc/v36/font-b.woff2'), true);

  const newCache = harness.cacheMap.get(CACHE_NAME);
  assert.equal(
    await (await newCache.match('./fonts/roboto/v30/font-a.woff2')).text(),
    'old-font-a',
  );
  assert.equal(
    await (await newCache.match('./fonts/notosanssc/v36/font-b.woff2')).text(),
    'fresh:./fonts/notosanssc/v36/font-b.woff2',
  );
});

test('failed precache deletes partial shell cache atomically', async () => {
  const newManifest = Object.fromEntries(
    CORE_ENTRIES.map((path) => [path, `hash-${path}`]),
  );
  const harness = createWorkerHarness({
    network: async (url) => {
      if (url === './precache-hashes.json') return makeResponse(newManifest);
      if (url === './main.dart.js') return makeResponse('error', 503);
      return makeResponse(`fresh:${url}`);
    },
  });

  await assert.rejects(() => harness.runInstall(), /HTTP 503/);
  assert.equal(harness.cacheMap.has(CACHE_NAME), false);
});
