/* Chế độ offline (app di động & bản xem trước): thay backend FastAPI bằng dữ liệu tĩnh (xuất từ CSDL thật) và
 * bản chuyển thể JS của app/retrieval.py + chế độ trả lời nguyên văn (extractive) của app/main.py.
 * app.js giữ nguyên như mã nguồn thật: mọi lời gọi fetch('/api/...') được trả lời tại đây. */
(() => {
  'use strict';
  const realFetch = window.fetch.bind(window);
  const RAG_TOP_K = 10;

  const loadJson = (p) => realFetch(p).then((r) => {
    if (!r.ok) throw new Error(`Không tải được ${p} (${r.status})`);
    return r.json();
  });

  const metaP = loadJson('data/meta.json');
  let unitsP = null;
  const artCache = new Map();

  // ---------------- Chuẩn hóa tiếng Việt (giống retrieval.vn_unaccent) ----------------
  const vnUnaccent = (t) => String(t || '').normalize('NFC').replace(/Đ/g, 'D').replace(/đ/g, 'd')
    .normalize('NFD').replace(/\p{Mn}/gu, '').toLowerCase();
  const escRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

  function extractTokens(text, stop, dropStop = true) {
    const raw = vnUnaccent(text).match(/[a-z0-9/]+/g) || [];
    const out = []; const seen = new Set();
    for (const t of raw) {
      if (t.length < 2 && !/^\d+$/.test(t)) continue;
      if (dropStop && stop.has(t)) continue;
      if (!seen.has(t)) { seen.add(t); out.push(t); }
    }
    return out;
  }

  const REF_WORDS = new Set(['dieu', 'khoan', 'diem', 'so', 'nghi', 'dinh', 'nd', 'luat', 'bo', 'thong', 'tu', 'tt', 'quyet', 'qd',
    'van', 'ban', 'hop', 'nhat', 'vbhn', 'cp', 'qh', 'qh13', 'qh14', 'qh15', 'qh16', 'vpqh', 'btc', 'nam',
    'cua', 'theo', 'trong', 'tai', 'noi', 'dung', 'gi', 'la', 'quy', 'xem', 'toan']);

  function expandQuery(q, lex) {
    const norm = vnUnaccent(q);
    const expansions = [];
    for (const [phrase, terms] of lex.synonyms) if (norm.includes(phrase)) expansions.push(...terms);
    const hints = [];
    for (const [abbr, full] of lex.shortcuts) if (new RegExp(`\\b${escRe(abbr)}\\b`).test(norm)) { expansions.push(full); hints.push(full); }
    for (const [, full] of lex.shortcuts) if (new RegExp(`\\b${escRe(full)}\\b`).test(norm) && !hints.includes(full)) hints.push(full);
    const art = norm.match(/\bdieu\s+(\d+[a-z]?)\b/);
    const clause = norm.match(/\bkhoan\s+(\d+[a-z]?)\b/);
    const docn = norm.match(/\b(\d{1,4}\/\d{4}(?:\/[a-z0-9-]+)?)\b/);
    const docShort = docn ? null : norm.match(/\b(?:nghi dinh|nd|luat|thong tu|tt|quyet dinh|qd)\s+(?:so\s+)?(\d{1,4})\b(?!\s*\/)/);
    // Câu chỉ gọi đích danh (giống retrieval._is_reference_only)
    let rest = norm; for (const h of hints) rest = rest.split(h).join(' ');
    const abbrs = new Set(lex.shortcuts.map(([a]) => a));
    const refOnly = (rest.match(/[a-z0-9]+/g) || []).every((w) => /^\d+$/.test(w) || REF_WORDS.has(w) || abbrs.has(w) || w.length === 1);
    return {
      expanded: expansions.length ? `${q} ${expansions.join(' ')}` : q,
      expansions,
      explicit: { article: art && art[1], clause: clause && clause[1], doc: docn && docn[1],
        docPrefix: docShort ? `${docShort[1]}/` : null, hints, refOnly },
    };
  }

  // ---------------- Nạp & lập chỉ mục 27.936 khoản/điểm ----------------
  function ensureUnits() {
    if (unitsP) return unitsP;
    unitsP = Promise.all([metaP, loadJson('data/units.json')]).then(([meta, raw]) => {
      const units = raw.u.map(([id, aid, loc, li, text], ord) => {
        const [did, anum, atitle, apath] = meta.arts[aid];
        const d = meta.docmeta[did];
        const lead = li >= 0 ? raw.leads[li] : null;
        const artLabel = atitle ? `Điều ${anum}. ${atitle}` : `Điều ${anum}`;
        const body = vnUnaccent(`${atitle} ${lead || ''} ${text}`);
        const search = vnUnaccent(`${d.number} ${d.title} ${apath.join(' ')} ${artLabel} ${lead || ''} ${text}`);
        return {
          ord, unit_id: id, article_id: aid, document_id: did, location: loc, lead_text: lead, text,
          article_number: anum, article_title: atitle, path: apath, doc: d,
          body, hay: vnUnaccent(`${d.number} ${d.title} `) + body,
          tok: ` ${(search.match(/[a-z0-9]+/g) || []).join(' ')} `,
          artTitleRaw: atitle, docNumN: vnUnaccent(d.number), docTitleN: vnUnaccent(d.title),
        };
      });
      return { meta, units };
    });
    return unitsP;
  }

  const countTok = (u, t) => { let n = 0, i = 0; const k = ` ${t} `; while ((i = u.tok.indexOf(k, i)) !== -1) { n++; i += k.length - 1; } return n; };
  const rankOf = (u, toks) => { let r = 0; for (const t of toks) { const c = countTok(u, t); if (c) r += 0.1 * (1 + Math.log(c)); } return r / (r + 1); };
  const clean = (t) => t.replace(/[^a-z0-9]/g, '');

  function hybridSearch(store, question, domain, topK) {
    const { meta, units } = store;
    const lex = meta.lexicon; const stop = new Set(lex.stopwords);
    const { expanded, expansions, explicit } = expandQuery(question, lex);
    let tokens = extractTokens(expanded, stop, true);
    if (!tokens.length) tokens = extractTokens(expanded, stop, false);
    if (!tokens.length) return [];
    const orToks = tokens.map(clean).filter((t) => t.length >= 2 || /^\d+$/.test(t)).slice(0, 28);
    const pool = domain ? units.filter((u) => (u.doc.domains || []).includes(domain)) : units;

    const scores = new Map();
    const add = (list, w) => list.forEach((u, i) => scores.set(u, (scores.get(u) || 0) + w / (60 + i + 1)));
    const byRank = (arr, toks) => arr.map((u) => [u, rankOf(u, toks)]).sort((a, b) => b[1] - a[1] || a[0].ord - b[0].ord).map((x) => x[0]);

    // 1) Dẫn chiếu tường minh: Điều X / Khoản Y / số hiệu hoặc tên văn bản -> luôn đứng đầu
    const explicitRank = new Map();
    if (explicit.article || explicit.doc) {
      const q1 = (withHint) => pool.filter((u) => (!explicit.article || u.article_number.toLowerCase() === explicit.article)
        && (!explicit.clause || u.location.includes(`Khoản ${explicit.clause} `))
        && (!explicit.doc || u.docNumN.includes(explicit.doc))
        && (!withHint || !explicit.docPrefix || u.docNumN.startsWith(explicit.docPrefix))
        && (!withHint || !explicit.hints.length || explicit.hints.some((h) => u.docTitleN.includes(h))));
      let hit = q1(true);
      if (!hit.length && (explicit.docPrefix || explicit.hints.length)) hit = q1(false);
      const ordered = (explicit.refOnly
        ? hit.slice().sort((a, b) => (a.document_id < b.document_id ? -1 : a.document_id > b.document_id ? 1 : a.ord - b.ord))
        : byRank(hit, orToks)).slice(0, 30);
      ordered.forEach((u, i) => explicitRank.set(u, i));
      add(ordered, 2.5);
    }
    // 2) Cụm thuật ngữ pháp lý đã mở rộng (khớp liền kề)
    const phrases = expansions.map((p) => vnUnaccent(p).split(/\s+/).map(clean).filter(Boolean).slice(0, 10))
      .filter((w) => w.length >= 2).slice(0, 8).map((w) => ` ${w.join(' ')} `);
    if (phrases.length) {
      const hit = pool.filter((u) => phrases.some((p) => u.tok.includes(p)));
      add(byRank(hit, orToks).slice(0, 40), 2.2);
    }
    // 3) Toàn văn: AND theo từ khóa gốc của câu hỏi, rồi OR mở rộng
    if (orToks.length) {
      const rawToks = extractTokens(question, stop, true).map(clean).filter(Boolean);
      if (rawToks.length >= 2 && rawToks.length <= 7) {
        const hit = pool.filter((u) => rawToks.every((t) => u.tok.includes(` ${t} `)));
        add(byRank(hit, rawToks).slice(0, 30), 1.8);
      }
      const hit = pool.filter((u) => orToks.some((t) => u.tok.includes(` ${t} `)));
      add(byRank(hit, orToks).slice(0, 60), 1.3);
    }
    // 5) Điểm thưởng (giống retrieval.py)
    const qn = vnUnaccent(question);
    const asksPenalty = ['phat', 'muc phat', 'bao nhieu', 'di tu', 'toi gi', 'xu ly', 'tru diem'].some((k) => qn.includes(k));
    const core = new Set(extractTokens(expanded, stop, true));
    const numQ = extractTokens(question, stop, true).filter((t) => /^\d+$/.test(t));
    const specific = expansions.filter((p) => p.split(' ').length >= 4).map(vnUnaccent);
    for (const [u, s0] of scores) {
      let s = s0;
      let matched = 0; for (const t of core) if (u.hay.includes(t)) matched++;
      s += (matched / Math.max(1, core.size)) * 0.045;
      if (specific.length) { const h = specific.filter((sp) => u.body.includes(sp)).length; if (h) s += 0.04 * h; }
      if (numQ.length) s += (numQ.filter((nt) => new RegExp(`\\b0*${escRe(nt)}\\b`).test(u.hay)).length / numQ.length) * 0.03;
      if (asksPenalty && ['phat tien', 'phat tu', 'phat canh cao', 'tru diem'].some((w) => u.body.includes(w))) s += 0.012;
      if (!u.doc.is_active || u.doc.replaced_by) s *= 0.6;
      if (explicitRank.has(u)) s += 1.0 + (30 - explicitRank.get(u)) * (explicit.refOnly ? 0.2 : 0.001);
      scores.set(u, s);
    }
    const ranked = [...scores.keys()].sort((a, b) => scores.get(b) - scores.get(a));
    if (!ranked.length) return [];
    const max = scores.get(ranked[0]) || 1;
    const selected = []; const cap = new Map();
    for (const u of ranked) {
      if ((cap.get(u.article_id) || 0) >= 3 && ranked.length > topK) continue;
      cap.set(u.article_id, (cap.get(u.article_id) || 0) + 1);
      selected.push({ u, score: Math.round(Math.min(1, scores.get(u) / max) * 1e4) / 1e4 });
      if (selected.length >= topK) break;
    }
    // 6) Kéo kèm điều khoản của văn bản sửa đổi nhắc đúng "Điều X"
    const have = new Set(selected.map((x) => x.u.unit_id));
    const pairs = [];
    for (const { u } of selected.slice(0, 5)) for (const a of (u.doc.amended_by || [])) {
      if (!pairs.some(([x, y]) => x === a && y === u.article_number)) pairs.push([a, u.article_number]);
    }
    for (const [amendNum, artNum] of pairs.slice(0, 3)) {
      const re = new RegExp(`Điều\\s+${escRe(artNum)}(?:\\s|$|[.,;:])`, 'i');
      units.filter((x) => x.doc.number === amendNum && re.test(x.artTitleRaw)).slice(0, 2).forEach((x) => {
        if (!have.has(x.unit_id)) { have.add(x.unit_id); selected.push({ u: x, score: 0.75 }); }
      });
    }
    return selected;
  }

  // ---------------- Dựng câu trả lời giống app/main.py (chế độ nguyên văn) ----------------
  const verbatim = (u) => (u.lead_text ? `${u.lead_text}\n${u.text}` : u.text);
  const fullPath = (u) => [...u.path, u.article_title ? `Điều ${u.article_number}. ${u.article_title}`.trim() : `Điều ${u.article_number}`];

  function buildWarnings(us) {
    const out = []; const seen = new Set(); const push = (m) => { if (!seen.has(m)) { seen.add(m); out.push(m); } };
    for (const u of us) {
      const d = u.doc;
      if (d.replaced_by) push(`Cảnh báo hiệu lực: Văn bản ${d.number} đã bị thay thế bởi ${d.replaced_by}.`);
      if (!d.is_active) push(`Cảnh báo hiệu lực: Văn bản ${d.number} hiện không còn hiệu lực toàn phần.`);
      if ((d.amended_by || []).length) push(`Lưu ý sửa đổi: Văn bản ${d.number} đã được sửa đổi, bổ sung một số điều bởi ${d.amended_by.join(', ')}. Vui lòng kiểm tra thêm quy định sửa đổi liên quan.`);
      const en = (d.effect_note || '').toLowerCase();
      if (en && ['sẽ được thay thế', 'sẽ được sửa đổi', 'tiếp tục được sửa đổi', 'tiếp tục có nội dung sửa đổi'].some((k) => en.includes(k))) {
        push(`Lộ trình hiệu lực (${d.number}): ${d.effect_note}`);
      }
    }
    return out;
  }

  function buildRelated(retr, usedArticles) {
    const out = []; const seen = new Set(usedArticles);
    for (const { u } of retr) {
      if (seen.has(u.article_id)) continue;
      seen.add(u.article_id);
      out.push({ article_id: u.article_id, document_number: u.doc.number, location: `Điều ${u.article_number}`, title: u.article_title || u.doc.title });
      if (out.length >= 5) break;
    }
    return out;
  }

  const qaLogs = new Map();
  const newId = () => [...crypto.getRandomValues(new Uint8Array(16))].map((b) => b.toString(16).padStart(2, '0')).join('');

  async function chat(body) {
    const store = await ensureUnits();
    const { meta } = store;
    const question = String(body.question || '').trim();
    if (question.length < 2) return [422, { detail: 'Câu hỏi quá ngắn.' }];
    const answerId = newId();
    const retr = hybridSearch(store, question, body.domain || null, RAG_TOP_K);
    const base = { answer_id: answerId, disclaimer: meta.texts.disclaimer, warnings: [], related_articles: [], citations: [] };
    let resp; let rejected = [];
    if (!retr.length) {
      resp = { ...base, status: 'no_basis', summary: meta.texts.no_basis };
      rejected = [{ reason: 'no_retrieval_hit' }];
    } else {
      const chosen = retr.slice(0, 4).map((x) => x.u);
      const lines = [meta.texts.extractive_intro,
        ...chosen.map((u, i) => `- ${u.location}, ${u.doc.number} (${u.doc.title}) [${i + 1}].`), meta.texts.extractive_outro];
      const citations = chosen.map((u, i) => ({
        index: i + 1, article_id: u.article_id, document_id: u.document_id, document_number: u.doc.number,
        document_title: u.doc.title, document_type: u.doc.doc_type, issued_date: u.doc.issued_date, location: u.location,
        path: fullPath(u), quote: verbatim(u), verified: true, source_url: u.doc.source_url, pdf_url: u.doc.file_url,
        effect_note: u.doc.effect_note,
      }));
      resp = { ...base, status: 'answered', summary: lines.join('\n'), citations,
        related_articles: buildRelated(retr, new Set(chosen.map((u) => u.article_id))), warnings: buildWarnings(chosen) };
    }
    const t = meta.stats.totals;
    t.qa_total += 1; if (resp.status === 'answered') t.qa_answered += 1; else t.qa_no_basis += 1;
    qaLogs.set(answerId, {
      answer_id: answerId, created_at: new Date().toISOString(), question, domain: body.domain || null, status: resp.status,
      retrieved_count: retr.length,
      retrieved_units: retr.map(({ u }) => ({ unit_id: u.unit_id, location: u.location, document_number: u.doc.number,
        source_name: u.doc.source_name, source_url: u.doc.source_url, file_sha256: u.doc.file_sha256, fetched_at: u.doc.fetched_at })),
      rejected,
    });
    return [200, resp];
  }

  async function search(params) {
    const q = params.get('q') || '';
    if (q.trim().length < 2) return [422, { detail: 'Từ khóa quá ngắn.' }];
    const limit = Math.min(50, Math.max(1, parseInt(params.get('limit') || '20', 10) || 20));
    const store = await ensureUnits();
    return [200, hybridSearch(store, q, params.get('domain') || null, limit).map(({ u, score }) => ({
      article_id: u.article_id, document_id: u.document_id, document_number: u.doc.number, document_title: u.doc.title,
      location: u.location, article_title: u.article_title ? `Điều ${u.article_number}. ${u.article_title}`.trim() : `Điều ${u.article_number}`,
      snippet: verbatim(u).slice(0, 320), score,
    }))];
  }

  async function article(id) {
    const meta = await metaP;
    const a = meta.arts[id];
    if (!a) return [404, { detail: 'Không tìm thấy điều luật yêu cầu.' }];
    if (!artCache.has(a[0])) artCache.set(a[0], loadJson(`data/art/${encodeURIComponent(a[0])}.json`));
    return [200, (await artCache.get(a[0]))[id]];
  }

  async function route(method, url, body) {
    const meta = await metaP;
    const p = url.pathname;
    let m;
    if (p === '/api/health') return [200, { status: 'ok', documents: meta.docs_all.length, articles: Object.keys(meta.arts).length, llm_provider: 'extractive' }];
    if (p === '/api/stats') return [200, { ...meta.stats, llm_provider: 'extractive', source: 'congbao.chinhphu.vn' }];
    if (p === '/api/domains') return [200, meta.domains_meta.map((d) => ({ ...d, document_count: (meta.docs_by_domain[d.id] || []).length }))];
    if (p === '/api/documents') {
      const dom = url.searchParams.get('domain');
      return [200, dom ? (meta.docs_by_domain[dom] || []) : meta.docs_all];
    }
    if ((m = p.match(/^\/api\/documents\/([^/]+)$/))) {
      const d = meta.details[decodeURIComponent(m[1])];
      return d ? [200, d] : [404, { detail: 'Không tìm thấy văn bản pháp luật yêu cầu.' }];
    }
    if ((m = p.match(/^\/api\/articles\/([^/]+)$/))) return article(decodeURIComponent(m[1]));
    if (p === '/api/search') return search(url.searchParams);
    if (p === '/api/chat' && method === 'POST') return chat(body || {});
    if ((m = p.match(/^\/api\/qa-logs\/([^/]+)$/))) {
      const log = qaLogs.get(decodeURIComponent(m[1]));
      return log ? [200, log] : [404, { detail: 'Không tìm thấy vết kiểm chứng cho mã câu trả lời này.' }];
    }
    return [404, { detail: 'Not Found' }];
  }

  window.fetch = async (input, init = {}) => {
    const raw = typeof input === 'string' ? input : input.url;
    const url = new URL(raw, location.href);
    if (!url.pathname.startsWith('/api/') && !raw.startsWith('/api/')) return realFetch(input, init);
    const path = raw.startsWith('/api/') ? new URL(raw, 'https://preview.local') : url;
    let body = null;
    try { body = init.body ? JSON.parse(init.body) : null; } catch (_) { body = null; }
    let status; let payload;
    try { [status, payload] = await route((init.method || 'GET').toUpperCase(), path, body); }
    catch (e) { status = 503; payload = { detail: `Bản xem trước chưa tải xong dữ liệu: ${e.message}` }; }
    return new Response(JSON.stringify(payload), { status, headers: { 'Content-Type': 'application/json' } });
  };

  // Tải sẵn chỉ mục tìm kiếm ở nền để lần hỏi đầu tiên không phải chờ
  metaP.then(() => setTimeout(ensureUnits, 300)).catch(() => {});
  window.__TPL_OFFLINE__ = { ensureUnits, hybridSearch };
})();
