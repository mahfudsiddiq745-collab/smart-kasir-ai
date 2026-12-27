// Daftar file dan versi diisi otomatis oleh tool/build_sw.py setelah build.
const VERSION = 'dev';
const PRECACHE = [];
const CACHE = 'smart-kasir-' + VERSION;

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(PRECACHE))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((k) => k.startsWith('smart-kasir-') && k !== CACHE)
          .map((k) => caches.delete(k))
      ))
      .then(() => self.clients.claim())
  );
});

// Jaringan dulu agar selalu terbaru; cache dipakai saat offline.
// Permintaan ke Supabase tidak pernah disimpan di cache.
self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  const cacheable = url.origin === self.location.origin ||
    ['fonts.gstatic.com', 'cdn.jsdelivr.net', 'unpkg.com'].includes(url.hostname);
  if (request.method !== 'GET' || !cacheable) return;

  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    try {
      const response = await fetch(request);
      if (response.ok) await cache.put(request, response.clone());
      return response;
    } catch (error) {
      const saved = await cache.match(request, { ignoreSearch: true });
      if (saved) return saved;
      if (request.mode === 'navigate') {
        const home = await cache.match('index.html');
        if (home) return home;
      }
      throw error;
    }
  })());
});
