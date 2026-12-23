// How much to draw, shared by both builds (lang-ta-godot carries a copy in its page head): level 1 on a first visit, one up
// after 8 smooth seconds, one down when more than a tenth of the last two seconds' frames came late, and not back up to a
// level that failed in this visit. If the browser takes the graphics away the game stops with a message: it never reloads by itself.
(function () {
  var W = window, KEY = 'langta.guard', top = 3, G = W.langtaGuard = { level: 1, hold: false }; // hold: a test keeps the level it asked for
  try { G.level = Math.min(top, JSON.parse(localStorage.getItem(KEY)).level); } catch (e) { /* first visit, or no storage */ }
  function to(level) { G.level = level; try { localStorage.setItem(KEY, JSON.stringify({ level: level })); } catch (e) { /* private window */ } G.settle(2); }
  var prev = 0, from = 0, frames = 0, late = 0, good = 0, lost = false;
  G.settle = function (s) { from = performance.now() + s * 1000; frames = late = 0; }; // opening something: do not judge the next s seconds
  G.reset = function () { top = 3; }; // the player asked for full graphics in Cài đặt
  G.bye = function (canvas) { canvas.langtaDone = true; }; // a scene we close ourselves is not a fault
  G.settle(4);
  function tick(t) {
    if (lost) return;
    requestAnimationFrame(tick);
    var gap = t - prev; prev = t;
    if (G.hold || t < from) return;
    if (gap > 1000) return G.settle(1); // back from another tab
    frames++; if (gap > 24) late++;
    if (t - from < 2000) return;
    var share = late / frames; from = t; frames = late = 0; good = share > 0.02 ? 0 : good + 1;
    if (share > 0.1 && G.level > 0) { top = G.level - 1; to(top); } else if (good >= 4 && G.level < top) { good = 0; to(G.level + 1); }
  }
  requestAnimationFrame(tick);
  addEventListener('webglcontextlost', function (e) {
    if (e.target.langtaDone || lost) return;
    e.preventDefault(); e.stopImmediatePropagation(); lost = true; to(0);
    W.requestAnimationFrame = function () { return 0; }; // nothing more is drawn
    var card = document.createElement('div'), b = document.createElement('button');
    card.className = 'guard'; card.textContent = 'Card đồ họa vừa ngắt Làng Ta, nên mình đã dừng game để máy bạn không bị nặng thêm. Dữ liệu chơi vẫn còn.';
    card.style.cssText = 'position:fixed;inset:0;z-index:2147483647;display:flex;flex-direction:column;gap:18px;align-items:center;justify-content:center;text-align:center;padding:24px;background:#8fd8ff;color:#3b2a1e;font:600 20px/1.5 Nunito,system-ui,sans-serif';
    b.textContent = 'Mở lại ở chế độ nhẹ'; b.onclick = function () { location.reload(); };
    b.style.cssText = 'font:800 18px Nunito,system-ui,sans-serif;padding:12px 22px;border:3px solid #3b2a1e;border-radius:16px;background:#ffd54a;color:#3b2a1e;cursor:pointer';
    card.appendChild(b); document.body.appendChild(card);
  }, true);
})();
