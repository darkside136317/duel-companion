// Keeps the app itself, so it opens without a connection. Card data, decks and
// rulings are not in here: lib/data/storage_web.dart keeps those.

// Filled in by tools/build_web.py.
const version = '';
const files = [];

const appCache = 'app-' + version;
const fontCache = 'fonts';
// Filled by lib/data/picture_source_web.dart.
const pictureCache = 'pictures';

const isOwn = (url) => url.startsWith(self.registration.scope);
const isFont = (url) => url.startsWith('https://fonts.gstatic.com/');
const isPicture = (url) => url.startsWith('https://images.ygoprodeck.com/');

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(appCache);
    await cache.addAll(files.map((file) => new Request(file, { cache: 'reload' })));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith('app-') && name !== appCache) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

async function keep(request, name) {
  const cache = await caches.open(name);
  const kept = await cache.match(request, { ignoreVary: true });
  if (kept) return kept;
  const response = await fetch(request);
  if (response.ok) await cache.put(request, response.clone());
  return response;
}

// Addresses the page loaded before this worker was there.
self.addEventListener('message', (event) => {
  if (!version) return;
  event.waitUntil(Promise.allSettled(event.data.map((url) =>
    isFont(url) ? keep(url, fontCache) : isOwn(url) && keep(url, appCache))));
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  if (isPicture(request.url) && request.destination === 'image') {
    event.respondWith((async () => {
      const cache = await caches.open(pictureCache);
      return await cache.match(request.url, { ignoreVary: true }) ?? fetch(request);
    })());
  } else if (isFont(request.url)) {
    event.respondWith(keep(request, fontCache));
  } else if (version && isOwn(request.url)) {
    event.respondWith(keep(
      request.mode === 'navigate' ? self.registration.scope : request, appCache));
  }
});
