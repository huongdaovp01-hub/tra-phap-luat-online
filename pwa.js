/* Bản web: đăng ký service worker (dùng offline), báo tiến độ tải dữ liệu, gợi ý "Thêm vào Màn hình chính" trên iPhone. */
(() => {
  'use strict';
  const standalone = window.navigator.standalone === true || window.matchMedia('(display-mode: standalone)').matches;
  const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

  let box = null;
  function show(html, { closable = false, hideAfter = 0 } = {}) {
    if (!box) {
      box = document.createElement('div');
      box.className = 'pwa-note';
      box.setAttribute('role', 'status');
      document.body.appendChild(box);
    }
    box.innerHTML = `<div class="pwa-note-text">${html}</div>` + (closable ? '<button type="button" class="pwa-note-close" aria-label="Đóng">×</button>' : '');
    box.hidden = false;
    const btn = box.querySelector('.pwa-note-close');
    if (btn) btn.onclick = () => { box.hidden = true; try { localStorage.setItem('tpl_hint_closed', '1'); } catch (_) {} };
    if (hideAfter) setTimeout(() => { if (box) box.hidden = true; }, hideAfter);
  }

  const shareIcon = '<svg width="14" height="16" viewBox="0 0 14 18" aria-hidden="true"><path d="M7 1v11M3 5l4-4 4 4M1 9v7a1 1 0 0 0 1 1h10a1 1 0 0 0 1-1V9" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  // Không che ô nhập câu hỏi: ẩn khi người dùng gửi câu hỏi hoặc chuyển tab (lần mở sau vẫn nhắc, trừ khi đã bấm ×)
  let quiet = false;
  const hideNote = () => { quiet = true; if (box) box.hidden = true; };
  document.addEventListener('submit', hideNote, true);
  document.addEventListener('click', (e) => { if (e.target.closest && e.target.closest('.tabbar, .chip, button[type="submit"]')) hideNote(); }, true);

  window.addEventListener('load', () => {
    let hinted = false;
    try { hinted = localStorage.getItem('tpl_hint_closed') === '1'; } catch (_) {}
    if (ios && !standalone && !hinted) {
      show(`Cài lên iPhone: bấm ${shareIcon} <b>Chia sẻ</b> → <b>Thêm vào MH chính</b>. Mở từ biểu tượng đó là dùng được cả khi không có mạng.`, { closable: true });
    }

    if (!('serviceWorker' in navigator)) return;
    navigator.serviceWorker.addEventListener('message', (e) => {
      const d = e.data || {};
      if (d.type !== 'tpl-progress') return;
      if (quiet || (box && box.querySelector('.pwa-note-close'))) return; // đang dùng app / đang hiện gợi ý: không làm phiền
      if (d.done < d.total) show(`Đang lưu dữ liệu để dùng offline… ${Math.round((d.done / d.total) * 100)}%`);
      else if (!sessionStorage.getItem('tpl_ready_shown')) {
        sessionStorage.setItem('tpl_ready_shown', '1');
        show('Đã lưu đủ dữ liệu — tra cứu được cả khi không có mạng.', { hideAfter: 3500 });
      }
    });
    navigator.serviceWorker.register('sw.js').then(() => navigator.serviceWorker.ready)
      .then((reg) => { if (reg.active) reg.active.postMessage('tpl-warm'); })
      .catch(() => { /* trình duyệt chặn service worker: vẫn dùng online bình thường */ });
  });
})();
