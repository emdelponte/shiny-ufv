// Minimal Service Worker for PWA
self.addEventListener('install', (event) => {
  console.log('Service Worker: Installed');
});

self.addEventListener('fetch', (event) => {
  // Simple pass-through (can be enhanced for offline support)
  event.respondWith(fetch(event.request));
});
