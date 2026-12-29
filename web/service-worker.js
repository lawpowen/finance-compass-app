// Keep "consent-" in future release cache names so installed clients can
// choose when to activate the next worker.
const CACHE_NAME = 'finance-compass-shell-consent-v0.10.1-sync48';
const SHELL_CACHE_PREFIX = 'finance-compass-shell-';
const CONSENT_CACHE_PREFIX = 'finance-compass-shell-consent-';
const PRECACHE_MANIFEST = './precache-hashes.json';
// Keep the complete rendering and local-database runtime available after a
// successful first load. Do not add user data here: it stays in Drift's
// browser storage, outside the HTTP cache.
// tool/build_web.ps1 and tool/build_web.sh fail the release when any entry
// below is missing from build/web, because one missing file rejects the whole
// install. Flutter's flutter_service_worker.js is deliberately absent: in 3.44
// it is only a self-unregistering cleanup stub. Dart2JS release builds load
// CanvasKit (standard or Chromium variant) rather than skwasm/wimp, so those
// unused WASM runtimes stay out of CORE to save ~11.7 MB on installs.
const CORE = [
  './',
  './index.html',
  './manifest.json',
  './version.json',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
  './icons/Icon-maskable-192.png',
  './icons/Icon-maskable-512.png',
  './pwa_bootstrap.js',
  './service-worker.js',
  './flutter_bootstrap.js',
  './flutter.js',
  './main.dart.js',
  './sqlite3.wasm',
  './drift_worker.js',
  './assets/AssetManifest.bin',
  './assets/AssetManifest.bin.json',
  './assets/FontManifest.json',
  './assets/NOTICES',
  './assets/assets/fonts/MiSans-Regular.ttf',
  './assets/assets/fonts/MisansTC-Regular.ttf',
  './assets/fonts/MaterialIcons-Regular.otf',
  './assets/packages/cupertino_icons/assets/CupertinoIcons.ttf',
  './assets/shaders/ink_sparkle.frag',
  './assets/shaders/stretch_effect.frag',
  './canvaskit/canvaskit.js',
  './canvaskit/canvaskit.wasm',
  // flutter.js selects this variant on Chromium browsers (Chrome/Edge).
  './canvaskit/chromium/canvaskit.js',
  './canvaskit/chromium/canvaskit.wasm',
  './fonts/SHA256SUMS',
];
// Same-origin CanvasKit fallback fonts (see web/flutter_bootstrap.js). The
// list is the checksum file, so every vendored subset is cached for offline
// text input without repeating ~100 hashed file names here.
const FONT_INDEX = './fonts/SHA256SUMS';
const PRECACHE_BATCH_SIZE = 6;

function parseChecksumIndex(text, prefix) {
  const entries = [];
  for (const line of text.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    const parts = trimmed.split(/\s+/);
    if (parts.length < 2) continue;
    entries.push({ hash: parts[0], path: `${prefix}${parts[1]}` });
  }
  return entries;
}

async function readManifest(cache) {
  try {
    const response = await cache.match(PRECACHE_MANIFEST);
    if (!response) return null;
    const parsed = await response.json();
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch (_) {
    return null;
  }
}

async function readFontHashMap(cache) {
  try {
    const response = await cache.match(FONT_INDEX);
    if (!response) return null;
    const map = Object.create(null);
    for (const entry of parseChecksumIndex(await response.text(), './fonts/')) {
      map[entry.path] = entry.hash;
    }
    return map;
  } catch (_) {
    return null;
  }
}

async function fetchReloadAndPut(cache, path) {
  let lastError;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const response = await fetch(new Request(path, { cache: 'reload' }));
      if (response.ok) {
        await cache.put(path, response);
        return;
      }
      lastError = new Error(`Failed to precache ${path}: HTTP ${response.status}`);
    } catch (error) {
      lastError = error;
    }
  }
  throw lastError ?? new Error(`Failed to precache ${path}`);
}

async function copyOrFetchCoreEntry(cache, oldShells, path, expectedHash) {
  if (path !== './service-worker.js' && typeof expectedHash === 'string' && expectedHash) {
    for (const oldShell of oldShells) {
      if (oldShell.manifest && oldShell.manifest[path] === expectedHash) {
        const hit = await oldShell.cache.match(path);
        if (hit) {
          await cache.put(path, hit.clone());
          return;
        }
      }
    }
  }
  await fetchReloadAndPut(cache, path);
}

async function copyOrFetchFont(cache, oldShells, entry) {
  for (const oldShell of oldShells) {
    if (oldShell.fontHashes && oldShell.fontHashes[entry.path] !== entry.hash) {
      continue;
    }
    const hit = await oldShell.cache.match(entry.path);
    if (hit) {
      await cache.put(entry.path, hit.clone());
      return;
    }
  }
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const response = await fetch(new Request(entry.path, { cache: 'default' }));
      if (response.ok) {
        await cache.put(entry.path, response);
        return;
      }
    } catch (_) {}
  }
  await cache.add(entry.path);
}

async function precache() {
  const manifestResponse = await fetch(new Request(PRECACHE_MANIFEST, { cache: 'reload' }));
  if (!manifestResponse.ok) {
    throw new Error(`Failed to load ${PRECACHE_MANIFEST}: HTTP ${manifestResponse.status}`);
  }
  const newManifest = await manifestResponse.clone().json();
  if (!newManifest || typeof newManifest !== 'object') {
    throw new Error(`Invalid ${PRECACHE_MANIFEST}`);
  }
  const existingKeys = (await caches.keys()).filter(
    (key) => key !== CACHE_NAME && key.startsWith(SHELL_CACHE_PREFIX),
  );
  const oldShells = await Promise.all(
    existingKeys.map(async (key) => {
      const oldCache = await caches.open(key);
      return {
        cache: oldCache,
        manifest: await readManifest(oldCache),
        fontHashes: await readFontHashMap(oldCache),
      };
    }),
  );
  const cache = await caches.open(CACHE_NAME);
  for (let i = 0; i < CORE.length; i += PRECACHE_BATCH_SIZE) {
    await Promise.all(
      CORE.slice(i, i + PRECACHE_BATCH_SIZE).map(
        (path) => copyOrFetchCoreEntry(cache, oldShells, path, newManifest[path]),
      ),
    );
  }
  await cache.put(PRECACHE_MANIFEST, manifestResponse);
  const index = await (await cache.match(FONT_INDEX)).text();
  const fonts = parseChecksumIndex(index, './fonts/');
  for (let i = 0; i < fonts.length; i += PRECACHE_BATCH_SIZE) {
    await Promise.all(
      fonts.slice(i, i + PRECACHE_BATCH_SIZE).map(
        (entry) => copyOrFetchFont(cache, oldShells, entry),
      ),
    );
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const hasConsentWorker = (await caches.keys()).some(
      (key) => key !== CACHE_NAME && key.startsWith(CONSENT_CACHE_PREFIX),
    );
    try {
      await precache();
    } catch (error) {
      await caches.delete(CACHE_NAME);
      throw error;
    }
    // Earlier app shells have no update button. Activate this transition once
    // without navigating open tabs so their next launch gets the new feature.
    if (!hasConsentWorker) await self.skipWaiting();
  })());
});

let pushGeneration = 0;

self.addEventListener('message', (event) => {
  const client = event.source;
  if (client?.type !== 'window' || !client.url.startsWith(self.registration.scope)) return;
  if (event.data?.type === 'finance-compass-push-transition') pushGeneration++;
  if (event.data?.type === 'finance-compass-activate-update') event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter((key) => key.startsWith(SHELL_CACHE_PREFIX) && key !== CACHE_NAME)
      .map((key) => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin ||
      url.pathname.startsWith(new URL('api/', self.registration.scope).pathname)) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE_NAME);
    const cached = await cache.match(request);
    if (cached) return cached;
    // A waiting worker uses its own cache. Refreshes and deep links should
    // still use the shell paired with this controlling worker.
    if (request.mode === 'navigate') {
      return await cache.match('./index.html') ?? fetch(request);
    }
    const response = await fetch(request);
    if (response.ok && response.type === 'basic' &&
        !/\b(?:private|no-store)\b/i.test(response.headers.get('Cache-Control') || '')) {
      await cache.put(request, response.clone()).catch(() => {});
    }
    return response;
  })());
});

// A push can be queued while another account owns this browser. The message
// carries its intended recipient; the server checks the live cookie AND the
// current endpoint before any account-specific text reaches the lock screen.
self.addEventListener('push', (event) => event.waitUntil((async () => {
  try {
    const generation = pushGeneration;
    const { accountId, notification } = event.data.json();
    if (typeof accountId !== 'string' || !accountId || !notification) return;
    const sub = await self.registration.pushManager.getSubscription();
    if (!sub) return;
    const verified = await fetch(new URL('/api/sync/v1/push/verify-delivery', self.registration.scope), {
      method: 'POST', credentials: 'same-origin', cache: 'no-store', redirect: 'error',
      headers: { 'Content-Type': 'application/json', 'X-Finance-Account': accountId },
      body: JSON.stringify({ endpoint: sub.endpoint }),
    });
    if (verified.status !== 204 || generation !== pushGeneration) return;
    const { title, body, tag } = notification;
    if (typeof title !== 'string' || typeof body !== 'string') return;
    await self.registration.showNotification(title.slice(0, 100), {
      body: body.slice(0, 300), icon: new URL('icons/Icon-192.png', self.registration.scope).href,
      tag: typeof tag === 'string' ? tag.slice(0, 160) : undefined,
      data: { accountId },
    });
    if (generation !== pushGeneration) {
      for (const item of await self.registration.getNotifications()) {
        if (item.data?.accountId === accountId && item.tag === tag) item.close();
      }
    }
  } catch (_) {
    // Offline, malformed, expired and unbound deliveries have no verified recipient.
  }
})()));

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const root = new URL(self.registration.scope);
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const client of windows) {
      const url = new URL(client.url);
      if (url.origin === root.origin && url.pathname.startsWith(root.pathname)) {
        try {
          await client.focus();
          return;
        } catch (_) {
          // The client can disappear between lookup and focus.
        }
      }
    }
    await self.clients.openWindow(root.href);
  })());
});
