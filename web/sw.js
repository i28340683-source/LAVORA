const CACHE_NAME = "lavora-runtime-v2";
const OFFLINE_URLS = ["./", "./index.html", "./manifest.json"];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(OFFLINE_URLS))
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((key) => key.startsWith("lavora-") && key !== CACHE_NAME)
          .map((key) => caches.delete(key))
      )
    ).then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  const url = new URL(request.url);

  if (
    request.method !== "GET" ||
    url.origin !== self.location.origin ||
    url.pathname.includes("/__/") ||
    url.pathname.includes("/api/")
  ) {
    return;
  }

  // Never serve cached Flutter runtime code: stale bootstrap/main.dart.js files
  // can leave GitHub Pages showing a blank screen after a deployment.
  const runtimeCode =
    url.pathname.endsWith(".js") ||
    url.pathname.endsWith(".mjs") ||
    url.pathname.endsWith(".wasm") ||
    url.pathname.includes("/assets/");

  if (runtimeCode) {
    event.respondWith(fetch(request, { cache: "no-store" }));
    return;
  }

  event.respondWith(
    fetch(request)
      .then((response) => {
        if (response && response.ok && response.type === "basic") {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
        }
        return response;
      })
      .catch(async () => {
        const cached = await caches.match(request);
        if (cached) return cached;

        if (request.mode === "navigate") {
          return (await caches.match("./index.html")) ||
            new Response("أنت غير متصل بالإنترنت", {
              status: 503,
              headers: { "Content-Type": "text/plain; charset=utf-8" }
            });
        }

        return new Response("", { status: 503 });
      })
  );
});
