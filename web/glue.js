// The page sizes the canvas itself (canvas_resize_policy=0), once, and again only when the window changes. Godot 4.3's own
// sizing compares the canvas with window size x display scale without rounding, so at 125% or 150% the two never matched
// and it made the canvas and every full-screen picture again, twice in every frame. (Later Godot versions round it.)
(function () {
  function fit() {
    var c = document.querySelector('canvas'), w = Math.floor(innerWidth * devicePixelRatio), h = Math.floor(innerHeight * devicePixelRatio);
    if (c.width !== w) c.width = w;
    if (c.height !== h) c.height = h;
    c.style.width = innerWidth + 'px'; c.style.height = innerHeight + 'px';
  }
  document.addEventListener('DOMContentLoaded', fit); addEventListener('resize', fit);
})();
// What Godot's page script asks of the graphics each frame, made cheap:
// - it copies its picture to the page after asking the GPU two questions (is the scissor on, which target is bound).
//   Each question waits for everything already sent to be worked through, so the processor and the graphics card took
//   turns instead of working side by side. The answers are known here, so nothing has to wait;
// - it also asked the browser to keep every finished picture, one more full-screen copy a frame that nobody reads;
// - and it must never wake a laptop's second graphics card (the switch can flash the screen).
(function () {
  var G = WebGL2RenderingContext.prototype, get = G.getParameter, on = G.enable, off = G.disable, bind = G.bindFramebuffer, open = HTMLCanvasElement.prototype.getContext;
  G.enable = function (x) { if (x === 3089) this.ltScissor = true; return on.call(this, x); };
  G.disable = function (x) { if (x === 3089) this.ltScissor = false; return off.call(this, x); };
  G.bindFramebuffer = function (t, f) { if (t !== 36008) this.ltTarget = f; return bind.call(this, t, f); };
  G.getParameter = function (p) { return p === 3089 ? !!this.ltScissor : p === 36006 ? this.ltTarget || null : get.call(this, p); };
  HTMLCanvasElement.prototype.getContext = function (t, a) { return open.call(this, t, /webgl/.test(t) ? Object.assign({}, a, { powerPreference: 'default', preserveDrawingBuffer: false }) : a); };
})();
// Quiet while the tab is hidden.
(function () {
  var all = [], make = window.AudioContext; if (!make) return;
  window.AudioContext = new Proxy(make, { construct: function (T, a) { var c = new T(...a); all.push(c); return c; } });
  document.addEventListener('visibilitychange', function () { all.forEach(function (c) { if (c.state !== 'closed') (document.hidden ? c.suspend() : c.resume()); }); });
})();
