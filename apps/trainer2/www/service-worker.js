// Guarda o app e as imagens já vistas para uso offline.
const CACHE = 'trainer2-v1';
self.addEventListener('install', e => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  // Imagens: cache primeiro (não mudam). Resto: rede primeiro, cache se offline.
  const cacheFirst = url.pathname.includes('/images/');
  e.respondWith(caches.open(CACHE).then(async c => {
    const hit = await c.match(e.request);
    if (cacheFirst && hit) return hit;
    try {
      const r = await fetch(e.request);
      if (r.ok) c.put(e.request, r.clone());
      return r;
    } catch (err) {
      if (hit) return hit;
      throw err;
    }
  }));
});
