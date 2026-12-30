// Tiene la pagina sul telefono: si apre subito, e a casa anche senza internet. Le versioni non si mischiano: una nuova si scarica tutta, e vale dalla volta dopo. Il numero in fondo a ogni indirizzo evita le copie vecchie rimaste per strada.
const VERSIONE = "prova", TUTTO = ["./", "app.css", "app.js", "base.js", "dita.js", "scrivi.js", "testi.js", "filo.js", "icona-180.png"];
self.addEventListener("install", (e) => e.waitUntil(caches.open(VERSIONE).then((c) => c.addAll(TUTTO.map((f) => new Request(`${f}?v=${VERSIONE}`, { cache: "reload" })))).then(() => self.skipWaiting())));
self.addEventListener("activate", (e) => e.waitUntil(caches.keys().then((k) => Promise.all(k.filter((n) => n !== VERSIONE).map((n) => caches.delete(n)))).then(() => self.clients.claim())));
self.addEventListener("fetch", (e) => {
  const u = new URL(e.request.url); if (e.request.method !== "GET" || u.origin !== location.origin) return;
  e.respondWith(caches.open(VERSIONE).then((c) => c.match(e.request.mode === "navigate" ? "./" : e.request, { ignoreSearch: true })).then((r) => r ?? fetch(e.request)));
});
