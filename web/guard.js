// How much to draw and how often, shared by both builds (lang-ta-godot carries a copy in its page head).
// - Level 1 on a first visit, one up after 8 smooth seconds, one down after 4 slow ones: more than a tenth of the frames late, or
//   the usual frame clearly longer than at 60 a second on a screen that can show 60. One hitch, however long, is not slowness.
//   A level that was slow from the start is not tried again until tomorrow, one that ran well before not in this visit.
// - Each level is on trial for its first ten seconds. A visit that ends in them without a goodbye (the machine froze, the
//   browser died) failed at that level: the next one starts below it.
// - Screens of 120 Hz and more get every second refresh (or third, or fourth).
// - One window draws at a time, whichever build is open in it: the one you came to last. Another in sight waits for a press.
//   If the save has changed meanwhile (G.old, set by what keeps it), a window that gets its turn back opens the page again.
// - If the browser takes the graphics away the game stops with a message and never reloads by itself; from then on it stays at
//   the lightest level, also in later visits, until the player asks for full graphics in Cài đặt.
(function () {
  var W = window, D = document, KEY = 'langta.guard', TURN = 'langta.luot', TOP = 3, today = new Date().toDateString(), saved = {};
  var G = W.langtaGuard = { level: 1, light: false, hold: false, mine: !D.hidden }; // light: kept at the lightest level after lost graphics; hold: a test keeps the level it asked for; mine: this window draws
  function real(l) { return [0, 1, 2, 3].indexOf(l) >= 0; }
  function put(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* no storage: this visit only */ } }
  try { saved = JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) { /* no storage, or a broken save */ }
  G.light = saved.light === true;
  var bad = saved.day === today && real(saved.bad) && saved.bad > 0 ? saved.bad : TOP + 1, now = TOP + 1, trial = null, tried = 0; // the lowest level that failed: today, in this visit
  function top() { return G.light ? 0 : Math.min(bad, now) - 1; }
  function keep() { put(KEY, JSON.stringify({ level: G.level, light: G.light, day: today, bad: bad > TOP ? undefined : bad, trial: trial === null ? undefined : trial })); }
  function to(level) { G.level = trial = level; proven = false; keep(); G.settle(2); }
  function failed(level) { if (level > 0) { if (proven) now = level; else bad = Math.min(bad, level); if (G.level > top()) to(top()); } }
  function passed() { if (trial !== null) { trial = null; keep(); } }
  G.reset = function () { G.light = false; bad = now = TOP + 1; to(G.level); };

  // one loop for everything that draws: whole refreshes only, so frames stay evenly spaced
  var raf = W.requestAnimationFrame.bind(W), waiting = new Map(), ids = 0, seen = 0, drawn = 0, gaps = [], refresh = 1000 / 60, pace = Infinity, every = 1, lost = false;
  W.requestAnimationFrame = function (f) { waiting.set(++ids, f); return ids; };
  W.cancelAnimationFrame = function (id) { waiting.delete(id); };
  function tick(t) {
    if (lost) return;
    raf(tick);
    if (t - seen > 3) gaps.push(t - seen); seen = t;
    if (gaps.length > 60) { refresh = gaps.sort(function (a, b) { return a - b; })[5]; pace = Math.min(pace, refresh); every = Math.max(1, Math.floor(1000 / refresh / 60 + 0.1)); gaps = []; } // the screen's own pace: its shortest usual gap (pace: the shortest so far, however slow the game is now)
    if (!G.mine || t - drawn < (every - 0.8) * refresh) return;
    judge(t, t - drawn); drawn = t;
    var due = Array.from(waiting.values()); waiting.clear();
    due.forEach(function (f) { try { f(t); } catch (e) { setTimeout(function () { throw e; }); } }); // one that fails does not stop the others
  }

  var from = 0, took = [], good = 0, slow = 0, stuck = 0, proven = false;
  G.settle = function (s) { from = performance.now() + s * 1000; took = []; tried = 0; }; // opening something: do not judge the next s seconds
  function judge(t, gap) {
    if (W.langtaOpen && (tried += Math.min(gap, 1000)) > 1e4) passed();
    if (G.hold) return;
    if (gap > 1000) { if (++stuck > 3) { stuck = 0; failed(G.level); } else { from = Math.max(from, t + 200); took = []; } return; } // back from sleep or another tab, unless it goes on like that
    if (t < from) return;
    stuck = 0; took.push(gap); if (t - from < 2000) return;
    var late = took.filter(function (g) { return g > 24; }).length / took.length, few = pace < 18 && took.sort(function (a, b) { return a - b; })[took.length >> 1] > 18.5;
    from = t; took = []; slow = late > 0.1 || few ? slow + 1 : 0; good = late > 0.02 || slow ? 0 : good + 1; if (good > 4) proven = true;
    if (slow > 1) { slow = 0; failed(G.level); } else if (good >= 4 && G.level < top()) { good = 0; to(G.level + 1); }
  }

  // Did the last visit die while a level was on trial? Not if its window is still there: every window holds a share of one lock.
  var locks = W.navigator && navigator.locks, died = function () { if (real(saved.trial)) failed(saved.trial); };
  G.level = Math.min(real(saved.level) ? saved.level : 1, top()); trial = G.level; keep(); G.settle(4);
  if (locks) { var stay = function () { locks.request('langta', { mode: 'shared' }, function () { return new Promise(function () {}); }); }; locks.request('langta', { ifAvailable: true }, function (alone) { if (alone) died(); }).then(stay, stay); } else died();
  addEventListener('pagehide', passed);

  function words(text, button, run, back) {
    var card = D.createElement('div'), b = D.createElement('button'), had = D.activeElement; card.className = 'guard'; card.textContent = text;
    card.style.cssText = 'position:fixed;inset:0;z-index:2147483647;display:flex;flex-direction:column;gap:18px;align-items:center;justify-content:center;text-align:center;padding:24px;color:#3b2a1e;font:600 20px/1.5 Nunito,system-ui,sans-serif;background:' + back;
    b.textContent = button; b.onclick = run; b.style.cssText = 'font:800 18px Nunito,system-ui,sans-serif;padding:12px 22px;border:3px solid #3b2a1e;border-radius:16px;background:#ffd54a;color:#3b2a1e;cursor:pointer';
    card.appendChild(b); D.body.appendChild(card); return { remove: function () { card.remove(); if (had) had.focus(); } }; // the keys go to the game again
  }

  // Whose turn it is to draw: coming to a window takes it, and the others hear that through the storage they share.
  var me = String(Math.random()), wait = null, again = false;
  function turn(on) {
    if (on) put(TURN, me); if (on === G.mine) return;
    G.mine = on; if (wait) wait.remove(); wait = on || D.hidden || lost ? null : words('Bạn đang chơi Làng Ta ở cửa sổ khác, nên cửa sổ này nghỉ cho nhẹ máy.', 'Chơi tiếp ở đây', come, 'rgba(255,248,225,.82)');
    G.settle(1); W.dispatchEvent(new Event('langta-luot')); // the sound follows
  }
  function come() { if (D.hidden || again) return; if (!lost && G.old && G.old()) { again = true; location.reload(); } else turn(true); }
  if (G.mine) put(TURN, me);
  addEventListener('storage', function (e) { if (e.key === TURN && e.newValue && e.newValue !== me) turn(false); });
  addEventListener('focus', come); addEventListener('click', come, true);
  D.addEventListener('visibilitychange', function () { if (D.hidden) passed(); else come(); });
  raf(tick);

  addEventListener('webglcontextlost', function (e) {
    if (lost) return;
    e.preventDefault(); e.stopImmediatePropagation(); lost = G.light = true; to(0); passed(); // nothing more is drawn
    words('Card đồ họa vừa ngắt Làng Ta, nên mình đã dừng game để máy bạn không bị nặng thêm. Dữ liệu chơi vẫn còn.', 'Mở lại ở chế độ nhẹ', function () { location.reload(); }, '#8fd8ff');
  }, true);
})();
