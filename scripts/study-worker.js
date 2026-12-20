// The packager prefixes this file with a build-specific cache name and asset map.
const prefix = 'anesthesia-study-';
const cacheName = prefix + revision;
const index = new URL('index.html', self.registration.scope).href;
const allowed = new Set(Object.keys(files).map(key => new URL(key, index).href));

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    // One atomic addAll. Reject stale assets and HTML fallback responses.
    await cache.addAll(Object.entries(files).map(([path, integrity]) =>
      new Request(new URL(path, index), {cache: 'reload', integrity})));
  })());
});

// Let open tabs finish on their own release before replacing it.
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== cacheName) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || request.headers.has('range')) return;
  const url = new URL(request.url);
  if (request.mode === 'navigate' && url.pathname === '/') url.pathname = '/index.html';
  if (url.origin === self.location.origin) url.search = '';
  if (!allowed.has(url.href)) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    return (await cache.match(url.href, {ignoreVary: true})) || fetch(request);
  })());
});
