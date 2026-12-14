// Change the version with each shell release.
const version = "home-stats-v1";
const shell = ["/", "/manifest.webmanifest", "/icon-192.png", "/icon-512.png",
               "/maskable.png", "/apple-touch-icon.png"];

self.addEventListener("install", event => {
  event.waitUntil(caches.open(version).then(cache => cache.addAll(shell)));
});
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith("home-stats-") && key !== version) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});
self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);
  if (url.origin !== location.origin) return;
  if (url.pathname.startsWith("/api/")) {
    event.respondWith(fetch(request, {cache: "no-store"}));
  } else if (request.method === "GET" && shell.includes(url.pathname)) {
    event.respondWith(caches.open(version).then(async cache =>
      await cache.match(url.pathname) || fetch(request)));
  }
});
