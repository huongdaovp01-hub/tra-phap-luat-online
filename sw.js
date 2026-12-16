/* Service worker của bản web (GitHub Pages): lưu toàn bộ giao diện + dữ liệu luật vào máy để tra cứu không cần mạng.
 * __VERSION__ và ["./", "app.js", "data/meta.json", "data/units.json", "fonts.css", "fonts/be-vietnam-pro-400-normal-latin-ext.woff2", "fonts/be-vietnam-pro-400-normal-latin.woff2", "fonts/be-vietnam-pro-400-normal-vietnamese.woff2", "fonts/be-vietnam-pro-500-normal-latin-ext.woff2", "fonts/be-vietnam-pro-500-normal-latin.woff2", "fonts/be-vietnam-pro-500-normal-vietnamese.woff2", "fonts/be-vietnam-pro-600-normal-latin-ext.woff2", "fonts/be-vietnam-pro-600-normal-latin.woff2", "fonts/be-vietnam-pro-600-normal-vietnamese.woff2", "fonts/be-vietnam-pro-700-normal-latin-ext.woff2", "fonts/be-vietnam-pro-700-normal-latin.woff2", "fonts/be-vietnam-pro-700-normal-vietnamese.woff2", "fonts/jetbrains-mono-400-normal-latin-ext.woff2", "fonts/jetbrains-mono-400-normal-latin.woff2", "fonts/jetbrains-mono-400-normal-vietnamese.woff2", "fonts/lexend-latin-500-normal.woff2", "fonts/lexend-latin-600-normal.woff2", "fonts/lexend-latin-700-normal.woff2", "fonts/lexend-latin-ext-500-normal.woff2", "fonts/lexend-latin-ext-600-normal.woff2", "fonts/lexend-latin-ext-700-normal.woff2", "fonts/lexend-vietnamese-500-normal.woff2", "fonts/lexend-vietnamese-600-normal.woff2", "fonts/lexend-vietnamese-700-normal.woff2", "fonts/noto-serif-400-italic-latin-ext.woff2", "fonts/noto-serif-400-italic-latin.woff2", "fonts/noto-serif-400-italic-vietnamese.woff2", "fonts/noto-serif-400-normal-latin-ext.woff2", "fonts/noto-serif-400-normal-latin.woff2", "fonts/noto-serif-400-normal-vietnamese.woff2", "icons/apple-touch-icon.png", "icons/icon-192.png", "icons/icon-512.png", "index.html", "manifest.webmanifest", "native-app.css", "native-app.js", "offline-api.js", "pwa.css", "pwa.js", "styles.css"] / ["data/art/blds-2015.json", "data/art/luat-an-ninh-mang-2025.json", "data/art/luat-bvdlcn-2025.json", "data/art/luat-chuyen-doi-so-2025.json", "data/art/luat-dan-so-2025.json", "data/art/luat-dau-tu-2025.json", "data/art/luat-quan-ly-thue-2025.json", "data/art/luat-sua-4-luat-thue-2026.json", "data/art/luat-thuong-mai-dien-tu-2025.json", "data/art/luat-tncn-2025.json", "data/art/luat-tri-tue-nhan-tao-2025.json", "data/art/luat-ttatgtdb-2024.json", "data/art/nd-14-2022.json", "data/art/nd-15-2020.json", "data/art/nd-168-2024.json", "data/art/nd-238-2026.json", "data/art/nd-282-2025.json", "data/art/vbhn-blhh-2025.json", "data/art/vbhn-blhs-2025.json", "data/art/vbhn-blld-2025.json", "data/art/vbhn-blttds-2026.json", "data/art/vbhn-bltths-2025.json", "data/art/vbhn-luat-bhxh-2025.json", "data/art/vbhn-luat-dat-dai-2026.json", "data/art/vbhn-luat-doanh-nghiep-2025.json", "data/art/vbhn-luat-duong-bo-2026.json", "data/art/vbhn-luat-gddt-2026.json", "data/art/vbhn-luat-gtgt-2026.json", "data/art/vbhn-luat-hngd-2025.json", "data/art/vbhn-luat-kdbds-2025.json", "data/art/vbhn-luat-nha-o-2025.json", "data/art/vbhn-luat-tndn-2026.json", "data/art/vbhn-luat-xlvphc-2025.json", "data/art/vbhn-xpvhc-thue-2024.json"] do build_pwa.py điền khi dựng. */
'use strict';

const VERSION = "2fb9af57be5a";
const CACHE = `tpl-${VERSION}`;
// Giao diện + chỉ mục tìm kiếm: phải có đủ mới cài xong
const CORE = ["./", "app.js", "data/meta.json", "data/units.json", "fonts.css", "fonts/be-vietnam-pro-400-normal-latin-ext.woff2", "fonts/be-vietnam-pro-400-normal-latin.woff2", "fonts/be-vietnam-pro-400-normal-vietnamese.woff2", "fonts/be-vietnam-pro-500-normal-latin-ext.woff2", "fonts/be-vietnam-pro-500-normal-latin.woff2", "fonts/be-vietnam-pro-500-normal-vietnamese.woff2", "fonts/be-vietnam-pro-600-normal-latin-ext.woff2", "fonts/be-vietnam-pro-600-normal-latin.woff2", "fonts/be-vietnam-pro-600-normal-vietnamese.woff2", "fonts/be-vietnam-pro-700-normal-latin-ext.woff2", "fonts/be-vietnam-pro-700-normal-latin.woff2", "fonts/be-vietnam-pro-700-normal-vietnamese.woff2", "fonts/jetbrains-mono-400-normal-latin-ext.woff2", "fonts/jetbrains-mono-400-normal-latin.woff2", "fonts/jetbrains-mono-400-normal-vietnamese.woff2", "fonts/lexend-latin-500-normal.woff2", "fonts/lexend-latin-600-normal.woff2", "fonts/lexend-latin-700-normal.woff2", "fonts/lexend-latin-ext-500-normal.woff2", "fonts/lexend-latin-ext-600-normal.woff2", "fonts/lexend-latin-ext-700-normal.woff2", "fonts/lexend-vietnamese-500-normal.woff2", "fonts/lexend-vietnamese-600-normal.woff2", "fonts/lexend-vietnamese-700-normal.woff2", "fonts/noto-serif-400-italic-latin-ext.woff2", "fonts/noto-serif-400-italic-latin.woff2", "fonts/noto-serif-400-italic-vietnamese.woff2", "fonts/noto-serif-400-normal-latin-ext.woff2", "fonts/noto-serif-400-normal-latin.woff2", "fonts/noto-serif-400-normal-vietnamese.woff2", "icons/apple-touch-icon.png", "icons/icon-192.png", "icons/icon-512.png", "index.html", "manifest.webmanifest", "native-app.css", "native-app.js", "offline-api.js", "pwa.css", "pwa.js", "styles.css"];
// Nguyên văn từng văn bản (~20 MB): tải dần ở nền sau khi cài
const BULK = ["data/art/blds-2015.json", "data/art/luat-an-ninh-mang-2025.json", "data/art/luat-bvdlcn-2025.json", "data/art/luat-chuyen-doi-so-2025.json", "data/art/luat-dan-so-2025.json", "data/art/luat-dau-tu-2025.json", "data/art/luat-quan-ly-thue-2025.json", "data/art/luat-sua-4-luat-thue-2026.json", "data/art/luat-thuong-mai-dien-tu-2025.json", "data/art/luat-tncn-2025.json", "data/art/luat-tri-tue-nhan-tao-2025.json", "data/art/luat-ttatgtdb-2024.json", "data/art/nd-14-2022.json", "data/art/nd-15-2020.json", "data/art/nd-168-2024.json", "data/art/nd-238-2026.json", "data/art/nd-282-2025.json", "data/art/vbhn-blhh-2025.json", "data/art/vbhn-blhs-2025.json", "data/art/vbhn-blld-2025.json", "data/art/vbhn-blttds-2026.json", "data/art/vbhn-bltths-2025.json", "data/art/vbhn-luat-bhxh-2025.json", "data/art/vbhn-luat-dat-dai-2026.json", "data/art/vbhn-luat-doanh-nghiep-2025.json", "data/art/vbhn-luat-duong-bo-2026.json", "data/art/vbhn-luat-gddt-2026.json", "data/art/vbhn-luat-gtgt-2026.json", "data/art/vbhn-luat-hngd-2025.json", "data/art/vbhn-luat-kdbds-2025.json", "data/art/vbhn-luat-nha-o-2025.json", "data/art/vbhn-luat-tndn-2026.json", "data/art/vbhn-luat-xlvphc-2025.json", "data/art/vbhn-xpvhc-thue-2024.json"];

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
