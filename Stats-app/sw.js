// Network first for the app shell, so a deploy reaches installed apps on the next open;
// the cache is only the fallback when the server can't be reached. API calls are never cached.
const version = "home-stats-v2";
const shell = ["/", "/manifest.webmanifest", "/icon-192.png", "/icon-512.png",
               "/maskable.png", "/apple-touch-icon.png"];

self.addEventListener("install", event => {
  self.skipWaiting();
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
    event.respondWith((async () => {
      const cache = await caches.open(version);
      try {
        const response = await fetch(request, {cache: "no-cache"});
        if (response.ok) await cache.put(url.pathname, response.clone());
        return response;
      } catch (e) {
        return (await cache.match(url.pathname)) || Response.error();
      }
    })());
  }
});
