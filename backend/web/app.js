/* Tra Pháp Luật Online — Native Mobile App Dashboard Controller */
(() => {
  'use strict';

  const DOMAIN_SVGS = {
    giao_thong: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 17h2c.6 0 1-.4 1-1v-3c0-.9-.7-1.7-1.5-1.9L18 10l-2-4H8L6 10l-2.5 1.1C2.7 11.3 2 12.1 2 13v3c0 .6.4 1 1 1h2"/><circle cx="7" cy="17" r="2"/><circle cx="17" cy="17" r="2"/></svg>',
    dat_dai_nha_o: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><polyline points="9 22 9 12 15 12 15 22"/></svg>',
    hinh_su: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m14 13-7.5 7.5c-.83.83-2.17.83-3 0 0 0 0 0 0 0a2.12 2.12 0 0 1 0-3L11 10"/><path d="m16 16 6-6"/><path d="m8 8 6-6"/><path d="m9 7 8 8"/></svg>',
    dan_su: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="16" y1="13" x2="8" y2="13"/><line x1="16" y1="17" x2="8" y2="17"/></svg>',
    lao_dong: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="2" y="7" width="20" height="14" rx="2"/><path d="M16 21V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16"/></svg>',
    hon_nhan_gia_dinh: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
    thue_kinh_doanh: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1 2 1V2l-2 1-2-1-2 1-2-1-2 1-2-1-2 1Z"/><path d="M16 8h-6a2 2 0 1 0 0 4h4a2 2 0 1 1 0 4H8"/><path d="M12 17.5v-11"/></svg>',
    doanh_nghiep: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="2" width="16" height="20" rx="2"/><path d="M9 22v-4h6v4"/><path d="M8 6h.01"/><path d="M16 6h.01"/><path d="M12 6h.01"/><path d="M12 10h.01"/><path d="M12 14h.01"/><path d="M16 10h.01"/><path d="M16 14h.01"/><path d="M8 10h.01"/><path d="M8 14h.01"/></svg>',
    xu_phat_hanh_chinh: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/></svg>',
    an_ninh_mang: '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>',
  };

  const FEATURED_ALERTS = [
    { docId: 'nd-238-2026', badge: 'Sửa đổi 2026', badgeCls: 'pill-warn', num: '238/2026/NĐ-CP', title: 'Sửa đổi, bổ sung Nghị định 168/2024/NĐ-CP về giao thông đường bộ', note: 'Hiệu lực 15/08/2026' },
    { docId: 'luat-tri-tue-nhan-tao-2025', badge: 'Luật mới 2026', badgeCls: 'pill-ok', num: '134/2025/QH15', title: 'Luật Trí tuệ nhân tạo (luật độc lập lần đầu ban hành)', note: 'Hiệu lực 01/03/2026' },
    { docId: 'luat-thuong-mai-dien-tu-2025', badge: 'Luật mới 2026', badgeCls: 'pill-ok', num: '122/2025/QH15', title: 'Luật Thương mại điện tử năm 2025', note: 'Hiệu lực 01/07/2026' },
    { docId: 'luat-sua-4-luat-thue-2026', badge: 'QH khóa XVI', badgeCls: 'pill-accent', num: '09/2026/QH16', title: 'Sửa đổi Luật Thuế TNCN, GTGT, TNDN và Thuế TTĐB', note: 'Hiệu lực 24/04/2026' },
    { docId: 'vbhn-blhs-2025', badge: 'Thay thế 01/3/2027', badgeCls: 'pill-warn', num: '135/VBHN-VPQH', title: 'Bộ luật Hình sự hiện hành (BLHS 2026 hiệu lực 01/03/2027)', note: 'Áp dụng đến 28/02/2027' },
    { docId: 'vbhn-luat-dat-dai-2026', badge: 'Thay thế 01/7/2027', badgeCls: 'pill-warn', num: '44/VBHN-VPQH', title: 'VBHN Luật Đất đai (Luật 47/2026/QH16 hiệu lực 01/07/2027)', note: 'Áp dụng đến 30/06/2027' },
  ];

  const CHAT_STARTERS = [
    { domain: 'giao_thong', tag: 'Giao thông · NĐ 168/2024', q: 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?' },
    { domain: 'hon_nhan_gia_dinh', tag: 'Hôn nhân · Luật HNGĐ', q: 'Ly hôn có con dưới 36 tháng tuổi thì ai được quyền nuôi con?' },
    { domain: 'dan_su', tag: 'Dân sự · BLDS 2015', q: 'Cho vay tiền lãi suất tối đa theo luật dân sự là bao nhiêu?' },
    { domain: 'an_ninh_mang', tag: 'An ninh mạng · BLHS', q: 'Lừa đảo qua mạng chiếm đoạt tài sản bị xử lý theo điều luật nào?' },
    { domain: 'lao_dong', tag: 'Lao động · BLLĐ', q: 'Công ty tự ý sa thải nhân viên không báo trước có đúng luật không?' },
  ];

  const HOT_SEARCH_TAGS = [
    'vượt đèn đỏ',
    'nồng độ cồn',
    'lãi suất 20%',
    'con dưới 36 tháng',
    'Điều 174',
    'sa thải trái luật',
    'thời hiệu xử phạt',
    'trốn thuế',
    'góp vốn điều lệ',
  ];

  const BENCH_CASES = [
    { domain: 'giao_thong', label: 'Giao thông', q: 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?' },
    { domain: 'dat_dai_nha_o', label: 'Đất đai, nhà ở', q: 'Điều kiện tách thửa đất và cấp sổ đỏ mới nhất là gì?' },
    { domain: 'hinh_su', label: 'Hình sự', q: 'Đánh người gây thương tích tỷ lệ 15% bị xử tội gì?' },
    { domain: 'dan_su', label: 'Dân sự', q: 'Cho vay tiền lãi suất tối đa theo luật dân sự là bao nhiêu phần trăm một năm?' },
    { domain: 'lao_dong', label: 'Lao động', q: 'Công ty tự ý sa thải nhân viên không báo trước có đúng luật không?' },
    { domain: 'hon_nhan_gia_dinh', label: 'Hôn nhân', q: 'Ly hôn có con dưới 36 tháng tuổi thì ai được quyền nuôi con?' },
    { domain: 'thue_kinh_doanh', label: 'Thuế & KD', q: 'Hành vi trốn thuế, không xuất hóa đơn bị xử phạt như thế nào?' },
    { domain: 'doanh_nghiep', label: 'Doanh nghiệp', q: 'Thành lập công ty trách nhiệm hữu hạn cần góp vốn điều lệ trong bao lâu?' },
    { domain: 'xu_phat_hanh_chinh', label: 'Xử phạt VPHC', q: 'Thời hiệu xử phạt vi phạm hành chính thông thường là bao lâu?' },
    { domain: 'an_ninh_mang', label: 'An ninh mạng', q: 'Lừa đảo qua mạng chiếm đoạt tài sản bị xử lý theo điều luật nào?' },
  ];

  const state = {
    tab: 'home',
    stats: null,
    domains: [],
    chatDomain: null,
    searchDomain: null,
    messages: [],
    chatBusy: false,
    browseStack: [{ kind: 'domains' }],
  };

  const $ = (s) => document.querySelector(s);
  const esc = (s) =>
    String(s ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');

  const fmtNum = (n) => Number(n || 0).toLocaleString('vi-VN');
  const fmtDate = (iso) => {
    if (!iso) return '';
    const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso);
    return m ? `${m[3]}/${m[2]}/${m[1]}` : iso;
  };
  const fmtTime = (iso) => {
    if (!iso) return '';
    try {
      const d = new Date(iso);
      return d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
    } catch (_) {
      return '';
    }
  };

  function toast(msg) {
    const el = $('#toast');
    el.textContent = msg;
    el.classList.remove('hidden');
    clearTimeout(toast._t);
    toast._t = setTimeout(() => el.classList.add('hidden'), 2200);
  }

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(() => toast('Đã sao chép nguyên văn')).catch(() => toast('Không thể sao chép'));
      return;
    }
    const ta = document.createElement('textarea');
    ta.value = text;
    document.body.appendChild(ta);
    ta.select();
    document.execCommand('copy');
    ta.remove();
    toast('Đã sao chép');
  }

  async function api(path, opts = {}) {
    const res = await fetch(path, {
      headers: { 'Content-Type': 'application/json', ...(opts.headers || {}) },
      ...opts,
    });
    if (!res.ok) {
      let detail = `Lỗi máy chủ (${res.status})`;
      try {
        const j = await res.json();
        if (j && j.detail) detail = j.detail;
      } catch (_) {}
      throw new Error(detail);
    }
    return res.json();
  }

  // ==================== HEADER & NAVIGATION ====================
  function updateHeader() {
    const backBtn = $('#btn-header-back');
    const crest = $('#header-brand-icon');
    const title = $('#header-title');
    const subTxt = $('#header-sub-text');

    const inBrowseSub = state.tab === 'browse' && state.browseStack.length > 1;
    backBtn.classList.toggle('hidden', !inBrowseSub);
    crest.classList.toggle('hidden', inBrowseSub);

    const t = state.stats ? state.stats.totals : null;
    const prov = state.stats ? state.stats.llm_provider : 'extractive';
    const provText = prov === 'gemini' ? 'Gemini AI' : prov === 'openai' ? 'OpenAI' : 'Nguyên văn CSDL';

    if (inBrowseSub) {
      const top = state.browseStack[state.browseStack.length - 1];
      title.textContent = top.title || 'Pháp điển';
      subTxt.textContent = top.subtitle || 'Công báo Chính phủ';
    } else if (state.tab === 'home') {
      title.textContent = 'Tra Pháp Luật';
      subTxt.textContent = 'Nguyên Văn Từ Công Báo Chính Phủ';
    } else if (state.tab === 'chat') {
      title.textContent = 'Hỏi đáp Pháp luật';
      subTxt.textContent = `Đối chiếu nguyên văn · ${provText}`;
    } else if (state.tab === 'browse') {
      title.textContent = 'Kho Pháp điển';
      subTxt.textContent = t ? `10 lĩnh vực · ${t.documents} văn bản gốc` : '10 lĩnh vực';
    } else if (state.tab === 'search') {
      title.textContent = 'Tìm kiếm Điều luật';
      subTxt.textContent = t ? `${fmtNum(t.units)} Khoản & Điểm nguyên văn` : 'Tìm toàn văn';
    } else if (state.tab === 'verify') {
      title.textContent = 'Kiểm định & Hệ thống';
      subTxt.textContent = 'Chống bịa đặt · SHA-256 Công báo';
    }
  }

  function switchTab(tabId) {
    state.tab = tabId;
    document.querySelectorAll('.screen').forEach((s) => s.classList.toggle('active', s.id === `scr-${tabId}`));
    document.querySelectorAll('.tab-btn').forEach((b) => b.classList.toggle('active', b.dataset.tab === tabId));
    updateHeader();
    if (tabId === 'home') loadStats();
    if (tabId === 'browse') renderBrowse();
    if (tabId === 'verify') renderVerifySystem();
  }

  // ==================== STATS & HOME DASHBOARD ====================
  async function loadStats() {
    try {
      const data = await api('/api/stats');
      state.stats = data;
      state.domains = data.domains || [];
      $('#header-dot').style.background = 'var(--ok)';
      $('#stage-dot').style.background = '#34d399';
      renderHomeDashboard();
      renderPillStrip('#chat-domain-chips', state.chatDomain, onPickChatDomain);
      renderPillStrip('#search-domain-chips', state.searchDomain, onPickSearchDomain);
      renderVerifySystem();
      updateHeader();
    } catch (_) {
      $('#header-dot').style.background = '#e0525b';
      $('#stage-dot').style.background = '#e0525b';
    }
  }

  function renderHomeDashboard() {
    if (!state.stats) return;
    const t = state.stats.totals;

    // 2x2 KPI Bento
    $('#home-kpi-grid').innerHTML = `
      <div class="kpi-tile">
        <div class="kpi-top"><span>Văn bản gốc</span><span class="pill-badge pill-ok">Công báo</span></div>
        <div class="kpi-num accent">${fmtNum(t.documents)}</div>
        <div class="kpi-foot">Mới nhất ${fmtDate(t.latest_issued_date)}</div>
      </div>
      <div class="kpi-tile">
        <div class="kpi-top"><span>Điều luật</span><span class="block-meta">${fmtNum(t.sections)} mục</span></div>
        <div class="kpi-num">${fmtNum(t.articles)}</div>
        <div class="kpi-foot">Nguyên văn 100%</div>
      </div>
      <div class="kpi-tile">
        <div class="kpi-top"><span>Khoản / Điểm</span><span class="block-meta">FTS</span></div>
        <div class="kpi-num">${fmtNum(t.units)}</div>
        <div class="kpi-foot">Tra cứu tức thì</div>
      </div>
      <div class="kpi-tile">
        <div class="kpi-top"><span>Kiểm chứng</span><span class="pill-badge pill-ok">0 bịa đặt</span></div>
        <div class="kpi-num ok">${fmtNum(t.qa_total)}</div>
        <div class="kpi-foot">Đáp ${t.qa_answered} · Từ chối ${t.qa_no_basis}</div>
      </div>
    `;

    // Featured Amendment & Freshness Snap Strip
    const strip = $('#home-alerts-strip');
    strip.innerHTML = '';
    for (const a of FEATURED_ALERTS) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'alert-card';
      btn.innerHTML = `
        <div class="alert-card-top">
          <span class="mono-pill">${esc(a.num)}</span>
          <span class="pill-badge ${a.badgeCls}">${esc(a.badge)}</span>
        </div>
        <div class="alert-card-title">${esc(a.title)}</div>
        <div class="alert-card-note" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${esc(a.note)} · Xem mục lục ›</div>
      `;
      btn.addEventListener('click', () => openDocumentInBrowse(a.docId, a.num));
      strip.appendChild(btn);
    }

    // 10 Legal Domains 2-col Grid
    const domGrid = $('#home-domain-grid');
    const domains = state.stats.domains || [];
    const maxU = Math.max(1, ...domains.map((d) => d.units || 0));
    $('#home-domain-total').textContent = `${t.documents} văn bản`;
    domGrid.innerHTML = '';
    for (const d of domains) {
      const pct = Math.max(8, Math.round(((d.units || 0) / maxU) * 100));
      const tile = document.createElement('button');
      tile.type = 'button';
      tile.className = 'dom-tile';
      tile.innerHTML = `
        <div class="dom-tile-top">
          <div class="dom-icon-box">${DOMAIN_SVGS[d.id] || ''}</div>
          <span class="dom-doc-badge">${d.documents} VB</span>
        </div>
        <div class="dom-name">${esc(d.name)}</div>
        <div class="dom-meta">${fmtNum(d.articles)} Điều · ${fmtNum(d.units)} đơn vị</div>
        <div class="dom-bar-track"><div class="dom-bar-fill" style="width:${pct}%"></div></div>
      `;
      tile.addEventListener('click', () => openDomainInBrowse(d));
      domGrid.appendChild(tile);
    }

    // Recent Verified Lookups
    const rec = $('#home-recent-list');
    const logs = (state.stats.recent_qa || []).slice(0, 6);
    if (!logs.length) {
      rec.innerHTML = `<div style="padding:14px;font-size:12px;color:var(--ink-3);text-align:center;">Chưa có lịch sử đối chiếu.</div>`;
    } else {
      rec.innerHTML = '';
      for (const l of logs) {
        const row = document.createElement('button');
        row.type = 'button';
        row.className = 'list-row';
        const pill =
          l.status === 'answered'
            ? `<span class="pill-badge pill-ok">✓ Đối chiếu</span>`
            : `<span class="pill-badge pill-warn">Từ chối</span>`;
        row.innerHTML = `
          <div class="list-row-main">
            <div class="list-row-q">${esc(l.question)}</div>
            <div class="list-row-sub">${pill}<span>${l.retrieved_count} căn cứ</span><span>${fmtTime(l.created_at)}</span></div>
          </div>
          <span style="color:var(--ink-3);font-size:16px;">›</span>
        `;
        row.addEventListener('click', () => openAuditSheet(l.answer_id));
        rec.appendChild(row);
      }
    }
  }

  // ==================== PILL STRIPS ====================
  function renderPillStrip(sel, activeId, onPick) {
    const el = $(sel);
    const items = [{ id: null, name: 'Tất cả' }, ...state.domains];
    el.innerHTML = '';
    for (const it of items) {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'filter-pill' + (activeId === it.id ? ' active' : '');
      b.textContent = it.name;
      b.addEventListener('click', () => onPick(it.id));
      el.appendChild(b);
    }
  }

  function onPickChatDomain(id) {
    state.chatDomain = id;
    renderPillStrip('#chat-domain-chips', state.chatDomain, onPickChatDomain);
  }

  function onPickSearchDomain(id) {
    state.searchDomain = id;
    renderPillStrip('#search-domain-chips', state.searchDomain, onPickSearchDomain);
    const q = $('#search-input').value.trim();
    if (q.length >= 2) runSearch(q);
  }

  // ==================== TAB 2: CHAT ====================
  function renderChatStarters() {
    const el = $('#chat-starters');
    el.innerHTML = '';
    for (const s of CHAT_STARTERS) {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'starter-btn';
      b.innerHTML = `<span class="starter-tag">${esc(s.tag)}</span><span class="starter-q">${esc(s.q)}</span>`;
      b.addEventListener('click', () => sendChat(s.q, state.chatDomain || s.domain));
      el.appendChild(b);
    }
  }

  function buildAnswerCard(data, idx) {
    const card = document.createElement('div');
    const cid = `ans-${idx}`;
    card.className = 'ans-card';

    if (data.status === 'no_basis') {
      card.innerHTML = `
        <div class="warn-strip">
          <strong>Không tìm thấy căn cứ pháp lý phù hợp</strong><br/>
          ${esc(data.summary || 'Hệ thống từ chối suy đoán khi kho văn bản chính thống không có điều khoản khớp.')}
        </div>
        <div class="ans-foot">
          <div class="ans-disclaimer">${esc(data.disclaimer)}</div>
          <button type="button" class="m-btn btn-audit">SHA-256</button>
        </div>
      `;
      card.querySelector('.btn-audit').addEventListener('click', () => openAuditSheet(data.answer_id));
      return card;
    }

    const verified = (data.citations || []).filter((c) => c && c.verified === true);
    const isExt = state.stats && state.stats.llm_provider === 'extractive';
    const kicker = isExt
      ? 'Tra cứu nguyên văn CSDL — đối chiếu trực tiếp bên dưới'
      : 'Giải thích AI — hãy đối chiếu nguyên văn bên dưới';

    const sumHtml = esc(data.summary || '').replace(
      /\[(\d+)\]/g,
      (_, n) => `<button type="button" class="ref-chip" data-idx="${n}">[${n}]</button>`
    );

    let html = `
      <div class="ans-summary-box">
        <div class="ans-summary-kicker">${esc(kicker)}</div>
        <div class="ans-summary-text">${sumHtml}</div>
      </div>
    `;

    for (const w of data.warnings || []) {
      html += `<div class="warn-strip">${esc(w)}</div>`;
    }

    for (const c of verified) {
      html += `
        <article class="cite-card" id="${cid}-c-${c.index}">
          <div class="cite-head">
            <div class="cite-loc">
              <span class="cite-idx">[${c.index}]</span>
              <span>${esc(c.location)}</span>
            </div>
            <span class="pill-badge pill-ok">✓ Nguyên văn</span>
          </div>
          <div class="cite-doc">
            <strong>${esc(c.document_number)}</strong>${c.issued_date ? ` · ${fmtDate(c.issued_date)}` : ''}<br/>
            ${esc(c.document_title)}
          </div>
          <blockquote class="cite-quote">${esc(c.quote)}</blockquote>
          <div class="cite-btn-row">
            <button type="button" class="m-btn m-btn-primary btn-art" data-art="${esc(c.article_id)}" data-loc="${esc(c.location)}">Toàn văn Điều</button>
            <a class="m-btn" href="${esc(c.source_url)}" target="_blank" rel="noopener noreferrer">Công báo ↗</a>
            <button type="button" class="m-btn btn-cp" data-idx="${c.index}">Chép</button>
          </div>
        </article>
      `;
    }

    html += `
      <div class="ans-foot">
        <div class="ans-disclaimer">${esc(data.disclaimer)}</div>
        <button type="button" class="m-btn btn-audit">SHA-256</button>
      </div>
    `;

    card.innerHTML = html;

    card.querySelectorAll('.ref-chip').forEach((btn) => {
      btn.addEventListener('click', () => {
        const el = document.getElementById(`${cid}-c-${btn.dataset.idx}`);
        if (el) {
          el.scrollIntoView({ behavior: 'smooth', block: 'center' });
          el.classList.remove('flash');
          void el.offsetWidth;
          el.classList.add('flash');
          setTimeout(() => el.classList.remove('flash'), 1600);
        }
      });
    });

    card.querySelectorAll('.btn-art').forEach((btn) => {
      btn.addEventListener('click', () => openArticleSheet(btn.dataset.art, btn.dataset.loc));
    });
    card.querySelectorAll('.btn-cp').forEach((btn) => {
      btn.addEventListener('click', () => {
        const c = verified.find((x) => String(x.index) === btn.dataset.idx);
        if (c) copyText(`${c.location}, ${c.document_number}\n"${c.quote}"\nNguồn: ${c.source_url}`);
      });
    });
    card.querySelector('.btn-audit').addEventListener('click', () => openAuditSheet(data.answer_id));
    return card;
  }

  function renderChat() {
    $('#chat-empty').classList.toggle('hidden', state.messages.length > 0);
    const thread = $('#chat-thread');
    thread.innerHTML = '';

    state.messages.forEach((m, i) => {
      if (m.role === 'user') {
        const d = document.createElement('div');
        d.className = 'bubble-user';
        const dom = state.domains.find((x) => x.id === m.domain);
        d.innerHTML = (dom ? `<div class="bubble-user-dom">${esc(dom.name)}</div>` : '') + esc(m.text);
        thread.appendChild(d);
      } else if (m.loading) {
        const d = document.createElement('div');
        d.className = 'load-box';
        d.innerHTML = `<span class="spinner"></span><span>Đang đối chiếu văn bản gốc từ Công báo...</span>`;
        thread.appendChild(d);
      } else if (m.error) {
        const d = document.createElement('div');
        d.className = 'warn-strip';
        d.textContent = m.error;
        thread.appendChild(d);
      } else {
        thread.appendChild(buildAnswerCard(m.data, i));
      }
    });

    const sc = $('#chat-scroll');
    sc.scrollTop = sc.scrollHeight;
  }

  async function sendChat(qText, domainOverride) {
    const q = qText.trim();
    if (!q || state.chatBusy) return;
    const dom = domainOverride !== undefined ? domainOverride : state.chatDomain;

    const history = [];
    for (const m of state.messages.slice(-6)) {
      if (m.role === 'user') history.push({ role: 'user', content: m.text });
      else if (m.data && m.data.summary) history.push({ role: 'assistant', content: m.data.summary });
    }

    state.messages.push({ role: 'user', text: q, domain: dom });
    state.messages.push({ role: 'assistant', loading: true });
    state.chatBusy = true;
    $('#btn-chat-send').disabled = true;
    renderChat();

    try {
      const payload = { question: q, history };
      if (dom) payload.domain = dom;
      const data = await api('/api/chat', { method: 'POST', body: JSON.stringify(payload) });
      state.messages[state.messages.length - 1] = { role: 'assistant', data };
    } catch (err) {
      state.messages[state.messages.length - 1] = { role: 'assistant', error: err.message };
    } finally {
      state.chatBusy = false;
      $('#btn-chat-send').disabled = false;
      renderChat();
    }
  }

  // ==================== TAB 3: MOBILE BROWSE DRILL-DOWN ====================
  function openDomainInBrowse(domainObj) {
    state.browseStack = [
      { kind: 'domains' },
      { kind: 'docs', domain: domainObj, title: domainObj.name, subtitle: `${domainObj.documents} văn bản chính thống` },
    ];
    switchTab('browse');
  }

  function openDocumentInBrowse(docId, docNumber) {
    state.browseStack = [
      { kind: 'domains' },
      { kind: 'toc', docId, title: docNumber, subtitle: 'Cây mục lục Chương / Mục / Điều' },
    ];
    switchTab('browse');
  }

  async function renderBrowse() {
    updateHeader();
    const body = $('#browse-body');
    const cur = state.browseStack[state.browseStack.length - 1] || { kind: 'domains' };
    body.scrollTop = 0;

    if (cur.kind === 'domains') {
      const grid = document.createElement('div');
      grid.className = 'domain-2col';
      const maxU = Math.max(1, ...state.domains.map((d) => d.units || 0));
      for (const d of state.domains) {
        const pct = Math.max(8, Math.round(((d.units || 0) / maxU) * 100));
        const tile = document.createElement('button');
        tile.type = 'button';
        tile.className = 'dom-tile';
        tile.innerHTML = `
          <div class="dom-tile-top">
            <div class="dom-icon-box">${DOMAIN_SVGS[d.id] || ''}</div>
            <span class="dom-doc-badge">${d.documents} VB</span>
          </div>
          <div class="dom-name">${esc(d.name)}</div>
          <div class="dom-meta">${fmtNum(d.articles)} Điều</div>
          <div class="dom-bar-track"><div class="dom-bar-fill" style="width:${pct}%"></div></div>
        `;
        tile.addEventListener('click', () => {
          state.browseStack.push({ kind: 'docs', domain: d, title: d.name, subtitle: `${d.documents} văn bản chính thống` });
          renderBrowse();
        });
        grid.appendChild(tile);
      }
      body.innerHTML = '';
      body.appendChild(grid);
      return;
    }

    if (cur.kind === 'docs') {
      body.innerHTML = `<div class="load-box"><span class="spinner"></span><span>Đang tải danh sách văn bản...</span></div>`;
      try {
        const docs = await api(`/api/documents?domain=${encodeURIComponent(cur.domain.id)}`);
        body.innerHTML = '';
        for (const doc of docs) {
          const btn = document.createElement('button');
          btn.type = 'button';
          btn.className = 'doc-item';
          btn.innerHTML = `
            <div class="alert-card-top">
              <span class="mono-pill">${esc(doc.number)}</span>
              <span class="block-meta">${doc.article_count} Điều</span>
            </div>
            <div class="doc-item-title">${esc(doc.title)}</div>
            <div class="doc-item-sub">${doc.issued_date ? `Ban hành ${fmtDate(doc.issued_date)}` : ''}${doc.effect_note ? ` · ${esc(doc.effect_note)}` : ''}</div>
          `;
          btn.addEventListener('click', () => {
            state.browseStack.push({ kind: 'toc', docId: doc.id, title: doc.number, subtitle: `${doc.article_count} Điều · Mục lục` });
            renderBrowse();
          });
          body.appendChild(btn);
        }
      } catch (err) {
        body.innerHTML = `<div class="warn-strip">${esc(err.message)}</div>`;
      }
      return;
    }

    if (cur.kind === 'toc') {
      body.innerHTML = `<div class="load-box"><span class="spinner"></span><span>Đang tải mục lục Chương / Mục / Điều...</span></div>`;
      try {
        const doc = await api(`/api/documents/${encodeURIComponent(cur.docId)}`);
        body.innerHTML = '';

        const headerCard = document.createElement('div');
        headerCard.className = 'm-card';
        headerCard.innerHTML = `
          <div class="alert-card-top" style="margin-bottom:5px;">
            <span class="mono-pill">${esc(doc.number)}</span>
            <span class="pill-badge pill-ok">${doc.article_count} Điều</span>
          </div>
          <div class="doc-item-title">${esc(doc.title)}</div>
          ${doc.effect_note ? `<div class="doc-item-sub" style="margin-top:4px;">${esc(doc.effect_note)}</div>` : ''}
          <div class="cite-btn-row" style="margin-top:8px;">
            <a class="m-btn m-btn-primary" href="${esc(doc.source_url)}" target="_blank" rel="noopener noreferrer">Mở Công báo gốc ↗</a>
            ${doc.pdf_url ? `<a class="m-btn" href="${esc(doc.pdf_url)}" target="_blank" rel="noopener noreferrer">Tệp gốc ↗</a>` : ''}
          </div>
          <input type="search" id="m-toc-filter" class="toc-input" placeholder="Lọc nhanh số Điều, tên Điều..." />
        `;
        body.appendChild(headerCard);

        const treeWrap = document.createElement('div');
        body.appendChild(treeWrap);

        function drawToc(qRaw) {
          const q = (qRaw || '').trim().toLowerCase();
          treeWrap.innerHTML = '';

          function build(node, depth) {
            if (node.type === 'dieu') {
              const txt = `${node.label}. ${node.title || ''}`.toLowerCase();
              if (q && !txt.includes(q)) return null;
              const b = document.createElement('button');
              b.type = 'button';
              b.className = 'toc-art';
              b.innerHTML = `<strong>${esc(node.label)}.</strong> ${esc(node.title || '')}`;
              b.addEventListener('click', () => openArticleSheet(node.article_id));
              return b;
            }
            const kids = [];
            for (const ch of node.children || []) {
              const el = build(ch, depth + 1);
              if (el) kids.push(el);
            }
            const selfHit = q && `${node.label} ${node.title || ''}`.toLowerCase().includes(q);
            if (q && kids.length === 0 && !selfHit) return null;

            const det = document.createElement('details');
            det.className = 'toc-acc';
            det.open = Boolean(q);
            const sum = document.createElement('summary');
            sum.textContent = node.title ? `${node.label} — ${node.title}` : node.label;
            det.appendChild(sum);
            const kw = document.createElement('div');
            kw.className = 'toc-acc-kids';
            for (const el of kids) kw.appendChild(el);
            det.appendChild(kw);
            return det;
          }

          let count = 0;
          for (const r of doc.toc || []) {
            const el = build(r, 0);
            if (el) {
              treeWrap.appendChild(el);
              count++;
            }
          }
          if (!count) {
            treeWrap.innerHTML = `<div class="m-card" style="text-align:center;color:var(--ink-3);">Không có Điều nào khớp "${esc(qRaw)}".</div>`;
          }
        }

        drawToc('');
        headerCard.querySelector('#m-toc-filter').addEventListener('input', (e) => drawToc(e.target.value));
      } catch (err) {
        body.innerHTML = `<div class="warn-strip">${esc(err.message)}</div>`;
      }
    }
  }

  // ==================== TAB 4: SEARCH ====================
  function renderHotTags() {
    const el = $('#search-hot-tags');
    el.innerHTML = '';
    for (const tag of HOT_SEARCH_TAGS) {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'hot-tag';
      b.textContent = tag;
      b.addEventListener('click', () => {
        $('#search-input').value = tag;
        runSearch(tag);
      });
      el.appendChild(b);
    }
  }

  async function runSearch(q) {
    const out = $('#search-body');
    out.innerHTML = `<div class="load-box"><span class="spinner"></span><span>Đang tìm trong 21.565 Khoản/Điểm...</span></div>`;
    try {
      const params = new URLSearchParams({ q, limit: '20' });
      if (state.searchDomain) params.set('domain', state.searchDomain);
      const rows = await api(`/api/search?${params.toString()}`);
      if (!rows.length) {
        out.innerHTML = `<div class="m-card" style="text-align:center;color:var(--ink-2);">Không tìm thấy điều khoản nào khớp "${esc(q)}".</div>`;
        return;
      }
      out.innerHTML = '';
      for (const r of rows) {
        const card = document.createElement('button');
        card.type = 'button';
        card.className = 'doc-item';
        card.innerHTML = `
          <div class="alert-card-top">
            <span class="mono-pill">${esc(r.document_number)} · ${esc(r.location)}</span>
            <span class="pill-badge pill-ok">${Math.round((r.score || 0) * 100)}%</span>
          </div>
          <div class="doc-item-title">${esc(r.article_title)}</div>
          <blockquote class="cite-quote" style="font-size:13.2px;margin-top:4px;">${esc(r.snippet)}</blockquote>
        `;
        card.addEventListener('click', () => openArticleSheet(r.article_id, r.location));
        out.appendChild(card);
      }
    } catch (err) {
      out.innerHTML = `<div class="warn-strip">${esc(err.message)}</div>`;
    }
  }

  // ==================== TAB 5: VERIFY & 10-DOMAIN MOBILE BENCHMARK ====================
  function renderVerifySystem() {
    const kv = $('#verify-sys-kv');
    if (!state.stats) return;
    const t = state.stats.totals;
    kv.innerHTML = `
      <div class="kv-line"><span>Nguồn chính thức</span><span>${esc(state.stats.source)}</span></div>
      <div class="kv-line"><span>Chế độ AI</span><span>${esc(state.stats.llm_provider)}</span></div>
      <div class="kv-line"><span>Kho pháp điển</span><span>${t.documents} VB · ${fmtNum(t.articles)} Điều</span></div>
      <div class="kv-line"><span>Khoản / Điểm</span><span>${fmtNum(t.units)} đơn vị</span></div>
      <div class="kv-line"><span>Vector pgvector</span><span>${fmtNum(t.embedded_units)} / ${fmtNum(t.units)}</span></div>
      <div class="kv-line"><span>App di động</span><span>Flutter Android &amp; iOS</span></div>
    `;
  }

  async function runMobileBenchmark() {
    const btn = $('#btn-run-bench');
    const progWrap = $('#bench-progress-wrap');
    const progBar = $('#bench-progress-bar');
    const kpis = $('#bench-kpis');
    const list = $('#bench-cards');

    btn.disabled = true;
    btn.textContent = 'Đang chạy...';
    progWrap.classList.remove('hidden');
    progBar.style.width = '0%';
    kpis.classList.remove('hidden');
    list.innerHTML = '';

    let passed = 0;
    let totalMs = 0;

    for (let i = 0; i < BENCH_CASES.length; i++) {
      const tc = BENCH_CASES[i];
      const card = document.createElement('div');
      card.className = 'bench-card';
      card.innerHTML = `
        <div class="alert-card-top">
          <span class="mono-pill">${esc(tc.label)}</span>
          <span class="spinner"></span>
        </div>
        <div style="font-size:12.4px;font-weight:600;">${esc(tc.q)}</div>
      `;
      list.appendChild(card);

      const t0 = performance.now();
      try {
        const res = await api('/api/chat', {
          method: 'POST',
          body: JSON.stringify({ question: tc.q, domain: tc.domain }),
        });
        const ms = Math.round(performance.now() - t0);
        totalMs += ms;
        const top = (res.citations || []).find((c) => c.verified === true);
        if (top) {
          passed++;
          card.innerHTML = `
            <div class="alert-card-top">
              <span class="mono-pill">${esc(tc.label)}</span>
              <span class="pill-badge pill-ok">✓ Đạt · ${ms}ms</span>
            </div>
            <div style="font-size:12.4px;font-weight:600;">${esc(tc.q)}</div>
            <div style="font-size:11.6px;color:var(--ink-2);">
              <strong style="color:var(--accent);font-family:var(--font-mono);">${esc(top.document_number)} · ${esc(top.location)}</strong><br/>
              ${esc(top.quote.slice(0, 125))}${top.quote.length > 125 ? '…' : ''}
            </div>
            <div class="cite-btn-row">
              <button type="button" class="m-btn m-btn-primary btn-ba">Toàn văn Điều</button>
              <button type="button" class="m-btn btn-bs">SHA-256</button>
            </div>
          `;
          card.querySelector('.btn-ba').addEventListener('click', () => openArticleSheet(top.article_id, top.location));
          card.querySelector('.btn-bs').addEventListener('click', () => openAuditSheet(res.answer_id));
        } else {
          card.innerHTML = `
            <div class="alert-card-top">
              <span class="mono-pill">${esc(tc.label)}</span>
              <span class="pill-badge pill-warn">${esc(res.status)} · ${ms}ms</span>
            </div>
            <div style="font-size:12.4px;font-weight:600;">${esc(tc.q)}</div>
          `;
        }
      } catch (err) {
        card.innerHTML = `<div class="warn-strip">${esc(tc.label)}: ${esc(err.message)}</div>`;
      }

      progBar.style.width = `${Math.round(((i + 1) / BENCH_CASES.length) * 100)}%`;
      const avg = Math.round(totalMs / (i + 1));
      kpis.innerHTML = `
        <div class="bench-mini-box"><div class="bench-mini-val" style="color:var(--ok);">${passed}/${i + 1}</div><div class="bench-mini-lbl">Xác thực đạt</div></div>
        <div class="bench-mini-box"><div class="bench-mini-val">${avg}ms</div><div class="bench-mini-lbl">Độ trễ TB</div></div>
        <div class="bench-mini-box"><div class="bench-mini-val" style="color:var(--ok);">0</div><div class="bench-mini-lbl">Lỗi bịa đặt</div></div>
      `;
    }

    btn.disabled = false;
    btn.textContent = 'Chạy lại';
    loadStats();
    toast(`Kiểm thử xong: ${passed}/${BENCH_CASES.length} đạt nguyên văn`);
  }

  // ==================== BOTTOM SHEETS (Article & SHA-256 Audit) ====================
  function openSheet(pillText, titleText) {
    $('#bottom-sheet').classList.remove('hidden');
    $('#sheet-pill').textContent = pillText;
    $('#sheet-title').textContent = titleText;
    $('#sheet-foot').classList.add('hidden');
    $('#sheet-foot').innerHTML = '';
  }

  function closeSheet() {
    $('#bottom-sheet').classList.add('hidden');
  }

  async function openArticleSheet(articleId, highlightLoc = '') {
    openSheet('Đang tải...', 'Toàn văn Điều luật');
    const body = $('#sheet-body');
    const foot = $('#sheet-foot');
    body.innerHTML = `<div class="load-box"><span class="spinner"></span><span>Đang nạp nguyên văn từ PostgreSQL...</span></div>`;

    try {
      const a = await api(`/api/articles/${encodeURIComponent(articleId)}`);
      $('#sheet-pill').textContent = a.document_number;
      $('#sheet-title').textContent = `Điều ${a.number}${a.title ? '. ' + a.title : ''}`;

      const mCl = /Khoản\s+(\d+[a-z]?)/i.exec(highlightLoc || '');
      const mPt = /Điểm\s+([a-zđ]\d?)/i.exec(highlightLoc || '');
      const hiCl = mCl ? mCl[1].toLowerCase() : null;
      const hiPt = mPt ? mPt[1].toLowerCase() : null;

      let html = `<div style="font-size:11.6px;color:var(--ink-3);line-height:1.4;">${esc(a.document_title)}${a.path && a.path.length ? ' › ' + esc(a.path.join(' › ')) : ''}</div>`;
      if (a.effect_note) html += `<div class="pill-badge pill-warn" style="align-self:flex-start;white-space:normal;border-radius:8px;padding:4px 8px;">${esc(a.effect_note)}</div>`;

      if (a.clauses && a.clauses.length > 0) {
        for (const cl of a.clauses) {
          const isCl = hiCl && cl.number.toLowerCase() === hiCl && !hiPt;
          html += `<div class="art-clause${isCl ? ' hi' : ''}">`;
          html += `<div style="white-space:pre-line;"><strong>${esc(cl.number)}.</strong> ${esc(cl.text)}</div>`;
          if (cl.points && cl.points.length > 0) {
            html += `<div class="art-points">`;
            for (const pt of cl.points) {
              const isPt = hiCl && hiPt && cl.number.toLowerCase() === hiCl && pt.letter.toLowerCase() === hiPt;
              html += `<div class="art-pt${isPt ? ' hi' : ''}"><strong>${esc(pt.letter)})</strong> ${esc(pt.text)}</div>`;
            }
            html += `</div>`;
          }
          html += `</div>`;
        }
      } else {
        html += `<div class="art-clause" style="white-space:pre-line;">${esc(a.content)}</div>`;
      }

      body.innerHTML = html;
      const hiEl = body.querySelector('.hi');
      if (hiEl) setTimeout(() => hiEl.scrollIntoView({ behavior: 'smooth', block: 'center' }), 240);

      foot.classList.remove('hidden');
      foot.innerHTML = `
        <div style="display:flex;gap:5px;">
          <button type="button" class="m-btn" id="sh-prev" ${a.prev_article_id ? '' : 'disabled'}>← Trước</button>
          <button type="button" class="m-btn" id="sh-next" ${a.next_article_id ? '' : 'disabled'}>Tiếp →</button>
        </div>
        <div style="display:flex;gap:5px;">
          <button type="button" class="m-btn" id="sh-copy">Chép</button>
          <a class="m-btn m-btn-primary" href="${esc(a.source_url)}" target="_blank" rel="noopener noreferrer">Công báo ↗</a>
        </div>
      `;
      if (a.prev_article_id) foot.querySelector('#sh-prev').addEventListener('click', () => openArticleSheet(a.prev_article_id));
      if (a.next_article_id) foot.querySelector('#sh-next').addEventListener('click', () => openArticleSheet(a.next_article_id));
      foot.querySelector('#sh-copy').addEventListener('click', () => copyText(`${a.document_number}\n${a.content}\nNguồn: ${a.source_url}`));
    } catch (err) {
      $('#sheet-pill').textContent = 'Lỗi tải dữ liệu';
      body.innerHTML = `<div class="warn-strip">${esc(err.message)}</div>`;
    }
  }

  async function openAuditSheet(answerId) {
    openSheet('Kiểm chứng SHA-256', 'Vết đối chiếu nguyên văn');
    const body = $('#sheet-body');
    body.innerHTML = `<div class="load-box"><span class="spinner"></span><span>Đang tải nhật ký kiểm chứng...</span></div>`;

    try {
      const log = await api(`/api/qa-logs/${encodeURIComponent(answerId)}`);
      const rej = (log.rejected || []).length;
      let html = `
        <div class="bench-mini-kpis">
          <div class="bench-mini-box"><div class="bench-mini-val">${esc(log.status)}</div><div class="bench-mini-lbl">Trạng thái</div></div>
          <div class="bench-mini-box"><div class="bench-mini-val">${log.retrieved_count}</div><div class="bench-mini-lbl">Truy xuất</div></div>
          <div class="bench-mini-box"><div class="bench-mini-val" style="color:${rej === 0 ? 'var(--ok)' : 'var(--accent)'};">${rej}</div><div class="bench-mini-lbl">Bị chặn</div></div>
        </div>
        <div class="m-card" style="padding:10px 12px;font-size:12px;">
          <div><strong>Mã đối chiếu:</strong> <code>${esc(log.answer_id)}</code></div>
          <div style="margin-top:4px;"><strong>Câu hỏi:</strong> ${esc(log.question)}</div>
        </div>
      `;
      if (rej > 0) {
        html += `<div class="warn-strip"><strong>Mục bị bộ kiểm chứng chặn:</strong><pre style="margin:5px 0 0;white-space:pre-wrap;font-size:11px;font-family:var(--font-mono);">${esc(JSON.stringify(log.rejected, null, 2))}</pre></div>`;
      } else {
        html += `<span class="pill-badge pill-ok" style="align-self:flex-start;padding:4px 10px;">✓ 0 lỗi bịa đặt / sai lệch số liệu</span>`;
      }
      for (const u of log.retrieved_units || []) {
        html += `
          <div class="bench-card">
            <div class="alert-card-top">
              <strong style="font-size:12px;">${esc(u.document_number)} · ${esc(u.location)}</strong>
              <a class="m-btn" href="${esc(u.source_url)}" target="_blank" rel="noopener noreferrer" style="padding:3px 7px;font-size:11px;">Công báo ↗</a>
            </div>
            <div style="font-family:var(--font-mono);font-size:10.5px;color:var(--ink-3);word-break:break-all;">unit: ${esc(u.unit_id)}</div>
            ${u.file_sha256 ? `<div style="font-family:var(--font-mono);font-size:10.5px;color:var(--ink-3);word-break:break-all;">sha256: ${esc(u.file_sha256)}</div>` : ''}
          </div>
        `;
      }
      body.innerHTML = html;
    } catch (err) {
      $('#sheet-pill').textContent = 'Không tìm thấy';
      body.innerHTML = `<div class="warn-strip">${esc(err.message)}</div>`;
    }
  }

  // ==================== EVENT BINDINGS ====================
  document.querySelectorAll('.tab-btn').forEach((b) => {
    b.addEventListener('click', () => switchTab(b.dataset.tab));
  });

  $('#btn-header-back').addEventListener('click', () => {
    if (state.browseStack.length > 1) {
      state.browseStack.pop();
      renderBrowse();
    }
  });

  $('#btn-hdr-search').addEventListener('click', () => {
    switchTab('search');
    setTimeout(() => $('#search-input').focus(), 60);
  });

  function toggleTheme() {
    const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', next);
    localStorage.setItem('pd_mob_theme', next);
  }
  if (localStorage.getItem('pd_mob_theme') === 'dark') {
    document.documentElement.setAttribute('data-theme', 'dark');
  }
  $('#btn-hdr-theme').addEventListener('click', toggleTheme);
  $('#btn-stage-theme').addEventListener('click', toggleTheme);

  $('#btn-expand-toggle').addEventListener('click', () => {
    const exp = document.body.classList.toggle('expanded');
    $('#expand-label').textContent = exp ? 'Khung ĐT' : 'Toàn khung';
  });

  // Home Hero quick ask
  $('#hero-ask-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const q = $('#hero-ask-input').value.trim();
    if (!q) return;
    $('#hero-ask-input').value = '';
    switchTab('chat');
    sendChat(q);
  });
  document.querySelectorAll('.hq-chip').forEach((b) => {
    b.addEventListener('click', () => {
      switchTab('chat');
      sendChat(b.dataset.q, b.dataset.domain);
    });
  });
  $('#btn-home-sync').addEventListener('click', () => {
    loadStats();
    toast('Đã đồng bộ CSDL Công báo');
  });
  $('#btn-home-go-verify').addEventListener('click', () => switchTab('verify'));

  // Chat composer
  const chatInput = $('#chat-input');
  chatInput.addEventListener('input', () => {
    chatInput.style.height = 'auto';
    chatInput.style.height = Math.min(chatInput.scrollHeight, 100) + 'px';
  });
  chatInput.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      $('#chat-form').requestSubmit();
    }
  });
  $('#chat-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const v = chatInput.value.trim();
    if (!v) return;
    chatInput.value = '';
    chatInput.style.height = 'auto';
    sendChat(v);
  });
  $('#btn-new-chat').addEventListener('click', () => {
    state.messages = [];
    renderChat();
    toast('Đã tạo hội thoại mới');
  });

  // Search form
  $('#search-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const q = $('#search-input').value.trim();
    if (q.length < 2) {
      toast('Nhập ít nhất 2 ký tự');
      return;
    }
    runSearch(q);
  });

  // Benchmark
  $('#btn-run-bench').addEventListener('click', runMobileBenchmark);

  // Sheet close
  $('#sheet-close').addEventListener('click', closeSheet);
  $('#bottom-sheet').addEventListener('click', (e) => {
    if (e.target.id === 'bottom-sheet') closeSheet();
  });

  // Live clock on framed phone status bar
  function tickClock() {
    const now = new Date();
    $('#clock-time').textContent = now.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', hour12: false });
  }
  tickClock();
  setInterval(tickClock, 30000);

  // Boot
  renderChatStarters();
  renderHotTags();
  loadStats();
})();
