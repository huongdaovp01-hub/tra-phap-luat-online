/* Service worker của bản web (GitHub Pages): lưu toàn bộ giao diện + dữ liệu luật vào máy để tra cứu không cần mạng.
 * __VERSION__ và __CORE__ / __BULK__ do build_pwa.py điền khi dựng. */
'use strict';

const VERSION = '__VERSION__';
const CACHE = `tpl-${VERSION}`;
// Giao diện + chỉ mục tìm kiếm: phải có đủ mới cài xong
const CORE = __CORE__;
// Nguyên văn từng văn bản (~20 MB): tải dần ở nền sau khi cài
const BULK = __BULK__;

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((c) => c.addAll(CORE)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const k of await caches.keys()) if (k.startsWith('tpl-') && k !== CACHE) await caches.delete(k);
    await self.clients.claim();
  })());
});

async function report(done, total) {
  for (const c of await self.clients.matchAll({ includeUncontrolled: true })) {
    c.postMessage({ type: 'tpl-progress', done, total });
  }
}

let warming = null;
async function warm() {
  const cache = await caches.open(CACHE);
  let done = 0;
  for (const url of BULK) {
    if (!(await cache.match(url))) {
      try { await cache.add(url); } catch (_) { break; } // mất mạng: lần mở sau tải tiếp
    }
    done += 1;
    if (done % 4 === 0 || done === BULK.length) await report(done, BULK.length);
  }
  warming = null;
}

self.addEventListener('message', (event) => {
  if (event.data === 'tpl-warm') {
    if (!warming) warming = warm();
    event.waitUntil(warming);
  }
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const hit = await cache.match(req, { ignoreSearch: true });
    if (hit) return hit;
    if (req.mode === 'navigate') {
      const shell = await cache.match('./index.html');
      if (shell) return shell;
    }
    const res = await fetch(req);
    if (res.ok) cache.put(req, res.clone());
    return res;
  })());
});
