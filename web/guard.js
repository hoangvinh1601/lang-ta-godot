// How much to draw and how often, shared by both builds (lang-ta-godot carries a copy in its page head): level 1 on a first
// visit, one up after 8 smooth seconds, one down when more than a tenth of the last two seconds' frames came late, and not back
// up to a level that failed in this visit. Screens of 120 Hz and more get every second refresh (or third, or fourth).
// If the browser takes the graphics away the game stops with a message and never reloads by itself; from then on it stays at
// the lightest level, also in later visits, until the player asks for full graphics in Cài đặt.
(function () {
  var W = window, KEY = 'langta.guard', TOP = 3, saved = {}, G = W.langtaGuard = { level: 1, light: false, hold: false }; // light: kept at the lightest level after lost graphics; hold: a test keeps the level it asked for
  try { saved = JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) { /* no storage, or a broken save */ }
  G.light = saved.light === true; var top = G.light ? 0 : TOP;
  if (G.light) G.level = 0; else if ([0, 1, 2, 3].indexOf(saved.level) >= 0) G.level = saved.level;
  function to(level) { G.level = level; try { localStorage.setItem(KEY, JSON.stringify({ level: level, light: G.light })); } catch (e) { /* private window */ } G.settle(2); }
  G.reset = function () { G.light = false; top = TOP; to(G.level); };
  G.bye = function (canvas) { canvas.langtaDone = true; }; // a scene we close ourselves is not a fault

  // one loop for everything that draws: whole refreshes only, so frames stay evenly spaced
  var raf = W.requestAnimationFrame.bind(W), waiting = new Map(), ids = 0, seen = 0, drawn = 0, gaps = [], refresh = 1000 / 60, every = 1, lost = false;
  W.requestAnimationFrame = function (f) { waiting.set(++ids, f); return ids; };
  W.cancelAnimationFrame = function (id) { waiting.delete(id); };
  function tick(t) {
    if (lost) return;
    raf(tick);
    if (t - seen > 3) gaps.push(t - seen); seen = t;
    if (gaps.length > 60) { refresh = gaps.sort(function (a, b) { return a - b; })[5]; every = Math.max(1, Math.floor(1000 / refresh / 60 + 0.1)); gaps = []; } // the screen's own pace: its shortest usual gap
    if (t - drawn < (every - 0.8) * refresh) return;
    judge(t, t - drawn); drawn = t;
    var now = Array.from(waiting.values()); waiting.clear();
    now.forEach(function (f) { try { f(t); } catch (e) { setTimeout(function () { throw e; }); } }); // one that fails does not stop the others
  }

  var from = 0, frames = 0, late = 0, good = 0;
  G.settle = function (s) { from = performance.now() + s * 1000; frames = late = 0; }; // opening something: do not judge the next s seconds
  function judge(t, gap) {
    if (G.hold || t < from) return;
    if (gap > 1000) return G.settle(1); // back from another tab
    frames++; if (gap > 24) late++;
    if (t - from < 2000) return;
    var share = late / frames; from = t; frames = late = 0; good = share > 0.02 ? 0 : good + 1;
    if (share > 0.1 && G.level > 0) { top = G.level - 1; to(top); } else if (good >= 4 && G.level < top) { good = 0; to(G.level + 1); }
  }
  G.settle(4); raf(tick);

  addEventListener('webglcontextlost', function (e) {
    if (e.target.langtaDone || lost) return;
    e.preventDefault(); e.stopImmediatePropagation(); lost = G.light = true; to(0); // nothing more is drawn
    var card = document.createElement('div'), b = document.createElement('button');
    card.className = 'guard'; card.textContent = 'Card đồ họa vừa ngắt Làng Ta, nên mình đã dừng game để máy bạn không bị nặng thêm. Dữ liệu chơi vẫn còn.';
    card.style.cssText = 'position:fixed;inset:0;z-index:2147483647;display:flex;flex-direction:column;gap:18px;align-items:center;justify-content:center;text-align:center;padding:24px;background:#8fd8ff;color:#3b2a1e;font:600 20px/1.5 Nunito,system-ui,sans-serif';
    b.textContent = 'Mở lại ở chế độ nhẹ'; b.onclick = function () { location.reload(); };
    b.style.cssText = 'font:800 18px Nunito,system-ui,sans-serif;padding:12px 22px;border:3px solid #3b2a1e;border-radius:16px;background:#ffd54a;color:#3b2a1e;cursor:pointer';
    card.appendChild(b); document.body.appendChild(card);
  }, true);
})();
