/* Tu Empleado Virtual v1.4.1 — © 2026 Héctor Valencia */
const CACHE = "empleado-v1.4.1";
const ARCHIVOS = ["./", "index.html", "app/index.html", "hv-intro.js", "arte.js", "qr.js", "icon.svg", "manifest.webmanifest", "descarga.html", "privacidad.html", "terminos.html"];

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ARCHIVOS)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", (e) => {
  e.waitUntil(
    caches.keys()
      .then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (e) => {
  const url = new URL(e.request.url);
  // Nunca cachear el servidor (RPC de Supabase): siempre red.
  if (url.hostname.endsWith("supabase.co") || url.pathname.includes("/rest/v1/rpc/")) return;
  if (e.request.method !== "GET") return;
  e.respondWith(
    caches.match(e.request, { ignoreSearch: true }).then((hit) => {
      const red = fetch(e.request)
        .then((r) => {
          if (r.ok && url.origin === location.origin) {
            const copia = r.clone();
            caches.open(CACHE).then((c) => c.put(e.request, copia));
          }
          return r;
        })
        .catch(() => hit);
      return hit || red;
    })
  );
});
