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
