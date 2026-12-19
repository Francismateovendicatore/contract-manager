/* Onyx · service worker.
   - Páginas (HTML): red primero; sin conexión se usa la última copia.
   - Librerías y fuentes (jsDelivr / Google Fonts): caché con actualización en segundo plano.
   - Supabase y cualquier otra petición: NO se interceptan (los datos siempre vienen en vivo). */
const VERSION = "onyx-v1";
const PAGES = VERSION + "-pages";
const LIBS = VERSION + "-libs";
const LIB_HOSTS = ["cdn.jsdelivr.net", "fonts.googleapis.com", "fonts.gstatic.com"];

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k.startsWith("onyx-") && k !== PAGES && k !== LIBS).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (e) => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  if (req.mode === "navigate" && url.origin === location.origin) {
    e.respondWith(
      fetch(req)
        .then((res) => { if (res.ok) { const copy = res.clone(); caches.open(PAGES).then((c) => c.put("/", copy)); } return res; })
        .catch(() => caches.match("/").then((r) => r || Response.error()))
    );
    return;
  }

  if (LIB_HOSTS.includes(url.hostname)) {
    e.respondWith(
      caches.open(LIBS).then((cache) =>
        cache.match(req).then((hit) => {
          const net = fetch(req).then((res) => { if (res.ok || res.type === "opaque") cache.put(req, res.clone()); return res; }).catch(() => hit);
          return hit || net;
        })
      )
    );
  }
});
