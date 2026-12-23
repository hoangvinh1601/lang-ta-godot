// Safe running, shared by both builds (lang-ta-godot carries a copy in its page head). It loads before the game and:
// - paces drawing to an even 60 or so frames a second at most (30 on the lightest level, 15 while another window is in use);
// - draws nothing while the tab is hidden, and only in one tab at a time, whichever build is open there;
// - stops for good when the browser drops the graphics, with a message. It never reloads by itself: a machine that
//   cannot carry the game would fail, reload and fail again, and the whole screen would flash black each time;
// - picks how much to draw: level 1 on a first visit, one step up after 8 smooth seconds, one step down as soon as
//   frames come late, and never back to a level that failed. The level that worked is where the next visit starts.
(function () {
  var W = window, D = document, KEY = 'langta.guard', TOP = 3, raf = W.requestAnimationFrame.bind(W);
  var saved = {}; try { saved = JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) { /* no storage: defaults */ }
  var G = W.langtaGuard = { level: 1, max: TOP, hz: 60, blocked: false, onlevel: null, count: 0 };
  function keep() { try { localStorage.setItem(KEY, JSON.stringify(saved)); } catch (e) { /* private window */ } }
  if (saved.day !== new Date().toDateString()) { saved.day = new Date().toDateString(); delete saved.bad; } // a level that failed gets a new try the next day
  var light = saved.light || saved.open; // a drawing fault, or a last visit that neither got through its first seconds nor closed normally
  saved.open = true; keep();
  if (light) { G.level = 0; G.max = 0; } else { G.max = Math.min(TOP, saved.bad > 0 ? saved.bad - 1 : TOP); G.level = Math.min(saved.level || 1, G.max); }

  // ---------- one paced frame loop for everything on the page ----------
  var waiting = new Map(), ids = 0, ticking = false, prev = 0, drawn = 0, gaps = [], blurred = false;
  function cap() { return blurred ? 15 : G.level === 0 ? 30 : 60; }
  function pump() { if (!ticking && !G.blocked && waiting.size) { ticking = true; raf(tick); } }
  function tick(t) {
    ticking = false;
    var gap = t - prev; prev = t;
    if (gap > 3 && gap < 40) { gaps.push(gap); if (gaps.length > 40) { gaps.sort(function (a, b) { return a - b; }); G.hz = Math.max(58, 1000 / gaps[4]); gaps = []; } } // the screen's own rate: its shortest usual gap
    if (G.blocked) return;
    var every = Math.max(1, Math.round(G.hz / cap())), step = every * 1000 / G.hz; // whole refreshes only, so frames stay evenly spaced
    if (t - drawn >= step - 500 / G.hz) {
      judge(t - drawn, step); drawn = t; G.count++;
      var now = Array.from(waiting.values()); waiting.clear();
      now.forEach(function (f) { try { f(t); } catch (e) { setTimeout(function () { throw e; }); } });
    }
    pump();
  }
  W.requestAnimationFrame = function (f) { waiting.set(++ids, f); pump(); return ids; };
  W.cancelAnimationFrame = function (id) { waiting.delete(id); };

  // ---------- how much to draw ----------
  var late = 0, smooth = 0, quiet = 0;
  G.settle = function (s) { late = smooth = 0; quiet = s; }; // loading or opening something: do not judge the next s seconds
  G.settle(4);
  function to(level) { G.level = level; if (!light) saved.level = level; keep(); late = smooth = 0; quiet = 2; if (G.onlevel) G.onlevel(level); }
  function judge(gap, step) {
    var s = gap / 1000; if (s > 1) return; // back from a pause
    if (G.hold) return; // a test keeps the level it asked for
    if (quiet > 0) { quiet -= s; return; }
    if (blurred) return;
    if (gap > Math.max(24, step * 1.5)) { late += s; smooth = Math.max(0, smooth - s * 4); } else { smooth += s; late = Math.max(0, late - s * 0.35); }
    if (late > 1.2 && G.level > 0) { saved.bad = Math.min(saved.bad || 9, G.level); G.max = G.level - 1; to(G.level - 1); }
    else if (smooth > 8) { if (saved.open) { saved.open = false; keep(); } if (G.level < G.max) to(G.level + 1); else smooth = 0; }
  }
  G.reset = function () { saved = { day: saved.day }; keep(); }; // the player asked for full graphics in Cài đặt: try again from the start

  // ---------- pauses and messages ----------
  var why = {}, card = null, heard = [];
  function update() {
    var was = G.blocked; G.blocked = !!(why.hidden || why.other || why.lost);
    heard.forEach(function (a) { if (a.state !== 'closed') (G.blocked ? a.suspend() : a.resume()).catch(function () {}); });
    if (was && !G.blocked) { prev = drawn = performance.now(); quiet = Math.max(quiet, 1); pump(); }
    if (was !== G.blocked) W.dispatchEvent(new Event('langta-pause'));
  }
  G.say = function (text, button, run) {
    if (card) card.remove();
    card = D.createElement('div'); card.className = 'guard';
    card.style.cssText = 'position:fixed;inset:0;z-index:2147483647;display:flex;flex-direction:column;gap:18px;align-items:center;justify-content:center;text-align:center;padding:24px;background:#8fd8ff;color:#3b2a1e;font:600 20px/1.5 Nunito,system-ui,sans-serif';
    var p = D.createElement('div'); p.textContent = text; p.style.maxWidth = '560px'; card.appendChild(p);
    var b = D.createElement('button'); b.textContent = button; b.onclick = run;
    b.style.cssText = 'font:800 18px Nunito,system-ui,sans-serif;padding:12px 22px;border:3px solid #3b2a1e;border-radius:16px;background:#ffd54a;color:#3b2a1e;cursor:pointer'; card.appendChild(b);
    (D.body || D.documentElement).appendChild(card);
  };
  G.bye = function (canvas) { canvas.langtaDone = true; }; // a scene we close ourselves is not a fault
  addEventListener('webglcontextlost', function (e) {
    if (e.target.langtaDone || why.lost) return;
    e.preventDefault(); e.stopImmediatePropagation();
    saved.light = true; saved.open = false; saved.lost = (saved.lost || 0) + 1; keep(); why.lost = true; update();
    G.say(saved.lost > 1 ? 'Card đồ họa lại ngắt Làng Ta dù đang ở chế độ nhẹ. Mình đã dừng hẳn game. Bạn nên đóng thẻ này, máy bạn sẽ bình thường lại.' : 'Card đồ họa vừa ngắt Làng Ta, nên mình đã dừng game để máy bạn không bị nặng thêm. Dữ liệu chơi vẫn còn.',
      'Mở lại ở chế độ nhẹ', function () { location.reload(); });
  }, true);
  D.addEventListener('visibilitychange', function () { why.hidden = D.hidden; update(); });
  addEventListener('blur', function () { blurred = true; }); addEventListener('focus', function () { blurred = false; G.settle(1); });
  addEventListener('pagehide', function () { saved.open = false; keep(); });
  // the newest tab plays; an older one stops drawing until you choose it again
  function claim() {
    why.other = false; update(); if (card && !why.lost) { card.remove(); card = null; }
    if (navigator.locks) navigator.locks.request('langta-choi', { steal: true }, function () { return new Promise(function () {}); }).catch(function () {
      why.other = true; update(); if (!why.lost) G.say('Làng Ta đang mở ở một thẻ khác, nên thẻ này tạm dừng cho nhẹ máy.', 'Chơi ở thẻ này', claim);
    });
  }
  claim();
  // the Godot build's sound: silent while paused
  ['AudioContext', 'webkitAudioContext'].forEach(function (n) { var A = W[n]; if (A) W[n] = new Proxy(A, { construct: function (T, a) { var c = new T(...a); heard.push(c); return c; } }); });
})();
