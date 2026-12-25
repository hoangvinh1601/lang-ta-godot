// The page sizes the canvas itself (canvas_resize_policy=0), once, and again only when the window changes. Godot 4.3's own
// sizing compares the canvas with window size x display scale without rounding, so at 125% or 150% the two never matched
// and it made the canvas and every full-screen picture again, twice in every frame. (Later Godot versions round it.)
(function () {
  function fit() {
    var c = document.querySelector('canvas'), w = Math.ceil(innerWidth * devicePixelRatio), h = Math.ceil(innerHeight * devicePixelRatio);
    if (c.width !== w) c.width = w;
    if (c.height !== h) c.height = h;
    c.style.width = w / devicePixelRatio + 'px'; c.style.height = h / devicePixelRatio + 'px'; // whole pixels of the screen, or at 125% each is a mix of two of ours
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
// Quiet while the tab is hidden, or the game is played in another window (guard.js).
function langtaQuiet() { return document.hidden || !!window.langtaGuard && langtaGuard.mine === false; }
(function () {
  var all = [], make = window.AudioContext; if (!make) return;
  window.AudioContext = new Proxy(make, { construct: function (T, a) { var c = new T(...a); all.push(c); return c; } });
  ['visibilitychange', 'langta-luot'].forEach(function (e) { addEventListener(e, function () { all.forEach(function (c) { if (c.state !== 'closed') (langtaQuiet() ? c.suspend() : c.resume()); }); }); });
})();
// Sound is the page's work, as in the web build: Godot 4.3 keeps every short sound it has ever played in the browser, 20 KB a
// footstep, and turns a whole song into 40 MB before its first note. Browsers allow sound only after a first tap (for a finger, once it lifts) or key.
(function () {
  var a = new Audio(), on = false, song = '', touched = false, ctx, kept = {}; a.loop = true; // a song is not fetched before it may sound: the first visit has enough to load
  window.langtaSounds = function (files) { // read with the game, so that each is there the moment it is wanted
    ctx = new AudioContext();
    files.forEach(function (f) { fetch(f).then(function (r) { return r.arrayBuffer(); }).then(function (b) { return ctx.decodeAudioData(b); }).then(function (b) { kept[f] = b; }, function () {}); });
  };
  window.langtaSound = function (file, volume) {
    if (!kept[file] || ctx.state !== 'running') return;
    var s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = kept[file]; g.gain.value = volume; s.connect(g).connect(ctx.destination); s.start();
  };
  function play(e) { if (e) touched = true; if (!touched || langtaQuiet()) return; if (ctx && ctx.state === 'suspended') ctx.resume(); if (!on) return; if (a.src !== song) a.src = song; if (a.paused) a.play().catch(function () {}); }
  window.langtaMusic = function (file, volume) {
    a.volume = volume; on = !!file; if (!on) return a.pause();
    song = new URL(file, document.baseURI).href; play();
  };
  ['pointerdown', 'pointerup', 'keydown'].forEach(function (e) { addEventListener(e, play, true); });
  ['visibilitychange', 'langta-luot'].forEach(function (e) { addEventListener(e, function () { if (langtaQuiet()) a.pause(); else play(); }); });
})();
// What the game remembers is the page's work too: Godot 4.3 gives every tab a copy of the saved files of its own and puts it
// back a moment later, over whatever another tab has saved since. Here it is written at once, and never over what this page
// has not seen; guard.js opens the page again when its turn comes back (src/game/store.js in the web build does the same).
(function () {
  var NAME = 'langta-godot.', here = {}, seen = {}; // what this page wrote; what it last found or left on the device
  function box(f) { try { return f(localStorage); } catch (e) { return null; } }
  function old() { return !!box(function (s) { return Object.keys(seen).some(function (k) { return s.getItem(NAME + k) !== seen[k]; }); }); }
  window.langtaGuard.old = old;
  window.langtaRead = function (k) { return k in here ? here[k] : box(function (s) { return (seen[k] = s.getItem(NAME + k)); }); };
  window.langtaWrite = function (k, text) { here[k] = text; if (!old()) box(function (s) { s.setItem(NAME + k, text); seen[k] = text; }); };
  window.langtaWipe = function (k) { delete here[k]; delete seen[k]; box(function (s) { s.removeItem(NAME + k); }); };
})();
