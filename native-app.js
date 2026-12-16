/* Chỉ dùng trong app Android/iOS: chạy trước app.js.
   Liên kết ra ngoài (Công báo, tệp gốc) do Capacitor tự mở bằng trình duyệt của máy. */
(() => {
  'use strict';
  // Giao diện Sáng/Tối theo cài đặt của điện thoại, trừ khi người dùng đã tự chọn trước đó.
  try {
    const media = window.matchMedia('(prefers-color-scheme: dark)');
    const apply = () => {
      if (localStorage.getItem('pd_mob_theme')) return;
      document.documentElement.setAttribute('data-theme', media.matches ? 'dark' : 'light');
    };
    apply();
    media.addEventListener('change', apply);
  } catch (_) { /* không có localStorage: giữ mặc định */ }
})();
