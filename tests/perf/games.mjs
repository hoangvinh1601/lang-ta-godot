// Is it smooth INSIDE each game, and does opening one stop the picture? Opens every game of the package by clicking as a
// player does, with the processor slowed to a weak laptop's speed (as tests/visual/smooth.mjs: draw commands are counted, not
// carried out), then the sounds: a song that comes after the first, and what footsteps leave behind in memory.
//   node tests/perf/games.mjs games|rounds|sounds <package> <route.json from route.gd> <out dir>        exit 1 when over the limits; EVERY=1 prints every
//   frame; FAULT=texImage2D makes every 20th such call take 150 ms: the check must turn red
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { serve, launch, open } from '../visual/browser.mjs';

const [part, dir, route, out] = process.argv.slice(2), R = JSON.parse(readFileSync(route)), S = JSON.parse(readFileSync(new URL('../visual/budget.json', import.meta.url))).smooth;
const MOST = { 1: { draws: 200, tris: 250e3 }, 3: { draws: 230, tris: 340e3 } }, OPENING = 100, GROWS = 1.5; // ms a frame may take while a game opens on the weak laptop; MB for ninety seconds on foot
mkdirSync(out, { recursive: true });
const site = await serve(dir), browser = await launch(), rows = [], why = [], wrong = [];

async function village(level) {
  const { page, errors, close } = await open(browser, 'about:blank', { width: 1280, height: 720 });
  await page.addInitScript(({ level, fault }) => {
    localStorage['langta.guard'] = JSON.stringify({ day: new Date().toDateString(), level });
    const P = WebGL2RenderingContext.prototype, n = (window.__n = { draws: 0, tris: 0, shaders: 0 }), link = P.linkProgram;
    const on = (f, tris) => { const o = P[f]; P[f] = function (...a) { n.draws++; n.tris += tris(a); if (!window.__swallow) return o.apply(this, a); }; };
    on('drawElements', (a) => a[1] / 3); on('drawArrays', (a) => a[2] / 3); on('drawElementsInstanced', (a) => a[1] / 3 * a[4]); on('drawArraysInstanced', (a) => a[2] / 3 * a[3]);
    for (const f of ['clear', 'clearBufferfv', 'blitFramebuffer']) { const o = P[f]; P[f] = function (...a) { if (!window.__swallow) return o.apply(this, a); }; }
    window.__press = 0; const add = EventTarget.prototype.addEventListener; // the game does its work for a press at once, before the next frame: it is part of that frame's wait
    EventTarget.prototype.addEventListener = function (type, f, ...o) { return add.call(this, type, /^(mouse|pointer|touch)/.test(type) && typeof f === 'function' ? function (e) { const t = __realNow(); try { return f.call(this, e); } finally { __press += __realNow() - t; } } : f, ...o); };
    P.linkProgram = function (...a) { n.shaders++; return link.apply(this, a); };
    const I = WebAssembly.instantiate, T = WebAssembly.instantiateStreaming, keep = (r) => { for (const v of Object.values((r.instance || r).exports)) if (v instanceof WebAssembly.Memory) window.__memory = v; return r; };
    WebAssembly.instantiate = (...a) => I(...a).then(keep); WebAssembly.instantiateStreaming = (...a) => T(...a).then(keep);
    // Everything a frame does is counted, what it hands to the graphics too. Run one after the other, frames would pile up in front of the
    // (software) graphics and some small call would then wait for its turn; so between two frames, off the clock, the graphics catches up.
    if (fault) { const o = P[fault]; let k = 0; P[fault] = function (...a) { if (window.__swallow && ++k % 20 === 0) for (const t = __realNow(); __realNow() - t < 150;); return o.apply(this, a); }; }
    window.__catchUp = () => document.querySelector('canvas').getContext('webgl2').getError();
    const heard = (window.__heard = { wait: [], cost: [], songs: [] }), start = AudioBufferSourceNode.prototype.start, sing = HTMLMediaElement.prototype.play; let asked = 0, say; // from the game's word to the note, and what it costs the frame
    AudioBufferSourceNode.prototype.start = function (...a) { heard.wait.push(__realNow() - asked + (this.context.baseLatency || 0) * 1000); return start.apply(this, a); };
    HTMLMediaElement.prototype.play = function () { heard.songs = [this]; return sing.call(this); };
    Object.defineProperty(window, 'langtaSound', { configurable: true, set: (f) => { say = f; }, get: () => (...a) => { asked = __realNow(); say(...a); heard.cost.push(__realNow() - asked); } });
    window.__frames = (n) => { const o = []; for (let i = 0; i < n; i++) { __catchUp(); const b = { ...__n }, t = __realNow() - __press; __press = 0; __step(1); o.push([__realNow() - t, __n.draws - b.draws, __n.tris - b.tris, __n.shaders - b.shaders]); } return o; };
    window.__bench = () => { const t = __realNow(), a = new Float64Array(4096); let x = 1.1; for (let i = 0; i < 1.2e7; i++) { x = (x * 1.0000001 + a[i & 4095]) % 7; a[(i * 7) & 4095] = x; } return __realNow() - t; };
  }, { level, fault: process.env.FAULT });
  await page.goto(site.url); await page.waitForFunction(() => window.__step); await page.evaluate(() => { window.langtaGuard.hold = true; });
  let ready = false; for (let i = 0; i < 900 && !ready; i++) { ready = await page.evaluate(() => { __step(2, 0); return !!window.langtaOpen; }); await page.waitForTimeout(50); }
  if (!ready) throw new Error('không mở được game');
  for (const key of S.keys) { await page.keyboard.press(key); await page.evaluate(() => __step(40, 10)); }
  await page.evaluate(() => { __step(120, 2); window.__swallow = true; __step(30); });
  return { page, errors, close };
}
const click = async (page, [x, y]) => { await page.mouse.move(x, y); await page.mouse.down(); await page.evaluate(() => __step(2)); await page.mouse.up(); };
const at = (list, k, q) => list.map((f) => f[k]).sort((a, b) => a - b)[Math.floor((list.length - 1) * q)];

const say = (r) => console.log([r.level, r.what, r.opening, r.shadersOpening, r.mid, r.p95, r.worst, r.draws, `${r.tris} / ${r.peak}`, r.shaders, r.back].join(' | '));
if (part === 'games') console.log('mức | trò | mở lâu nhất ms | shader lúc mở | giữa | 95% | tệ nhất ms | lệnh vẽ | tam giác 85% / nhiều nhất | shader giữa ván | về làng ms');
for (const level of part === 'games' ? [1, 3] : []) {
  const { page, errors, close } = await village(level), cdp = await page.context().newCDPSession(page), frames = (n) => page.evaluate((n) => __frames(n), n);
  await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
  const bench = Math.min(...[await page.evaluate(() => __bench()), await page.evaluate(() => __bench()), await page.evaluate(() => __bench())]), scale = S.bench / bench; console.log(`mức ${level}, hệ số máy ${scale.toFixed(2)}`);
  const row = (what, opening, play, back) => {
    const r = { level, what, opening: Math.round(at(opening, 0, 1) * scale), shadersOpening: opening.reduce((s, f) => s + f[3], 0), mid: +(at(play, 0, 0.5) * scale).toFixed(1), p95: +(at(play, 0, 0.95) * scale).toFixed(1), worst: Math.round(at(play, 0, 1) * scale), draws: at(play, 1, 1), tris: Math.round(at(play, 2, 0.85)), peak: Math.round(at(play, 2, 1)), shaders: play.reduce((s, f) => s + f[3], 0), back: Math.round(at(back, 0, 1) * scale) };
    r.frames = { opening: opening.map((f) => Math.round(f[0] * scale)), play: play.map((f) => Math.round(f[0] * scale)), back: back.map((f) => Math.round(f[0] * scale)) }; rows.push(r); say(r); if (process.env.EVERY) for (const [k, l] of Object.entries(r.frames)) console.log(`   ${k}: ${l.join(' ')}`); const over = (k, most) => { if (r[k] > most) why.push(`mức ${level}, ${what}: ${k} ${r[k]}, mức cho phép ${most}`); };
    over('opening', OPENING); over('shadersOpening', 0); over('p95', S.p95); over('shaders', 0); over('back', OPENING); for (const k in MOST[level]) over(k, MOST[level][k]);
  };
  await page.keyboard.down('w'); await frames(60); const foot = await frames(200); await page.keyboard.up('w'); row('đi trong làng', [[0, 0, 0, 0]], foot, [[0, 0, 0, 0]]);
  for (const [name, g] of Object.entries(R.games)) {
    const opening = []; for (const p of g.open) { await click(page, p); opening.push(...(await frames(20))); }
    const play = []; for (let i = 0; i < 4; i++) { await page.keyboard.down(' '); play.push(...(await frames(5))); await page.keyboard.up(' '); await page.keyboard.down('w'); play.push(...(await frames(45))); await page.keyboard.up('w'); }
    if (level === 3) { await page.evaluate(() => { window.__swallow = false; __step(2, 1); }); writeFileSync(`${out}/${Object.keys(R.games).indexOf(name)}.png`, await page.screenshot()); await page.evaluate(() => { window.__swallow = true; }); } // to see that it was the game
    await click(page, g.close); const back = await frames(30); row(name, opening, play, back);
  }
  wrong.push(...errors); await close();
}

const used = (page) => page.evaluate(() => { const a = new Uint32Array(__memory.buffer); let pages = 0; for (let q = 0; q < a.length; q += 1024) for (let k = q; k < q + 1024; k += 16) if (a[k]) { pages++; break; } return +(pages * 4096 / 1e6).toFixed(1); });
if (part === 'rounds') { // the same seven games over and over: what they leave behind
  const { page, errors, close } = await village(1), had = [];
  for (let r = 0; r < 9; r++) {
    for (const g of Object.values(R.games)) { for (const p of g.open) { await click(page, p); await page.evaluate(() => __step(20)); } await page.evaluate(() => __step(90)); await click(page, g.close); await page.evaluate(() => __step(30)); }
    had.push(await used(page));
  }
  console.log(`Bộ nhớ sau mỗi vòng ${Object.keys(R.games).length} trò: ${had.join(' ')} MB`); if (had.at(-1) - had[2] > GROWS) why.push(`bộ nhớ tăng ${(had.at(-1) - had[2]).toFixed(1)} MB sau 6 vòng, mức cho phép ${GROWS}`);
  wrong.push(...errors); await close();
}
if (part === 'sounds') { // on a clock that runs as fast as the real one
  const { page, errors, close } = await village(1), songs = []; page.on('response', (r) => /music\/.*mp3/.test(r.url()) && songs.push(`${r.status()} ${r.url().split('/').pop()}`));
  const second = () => page.evaluate(async () => { const t = __realNow(); __step(60); await new Promise((ok) => { const c = new MessageChannel(), look = () => (__realNow() - t < 1000 ? c.port2.postMessage(0) : ok()); c.port1.onmessage = look; look(); }); });
  const walk = async (s) => { for (let i = 0; i < s; i++) { const k = 'ws'[(i >> 2) & 1]; await page.keyboard.down(k); await second(); await page.keyboard.up(k); } };
  await walk(30); const a = await used(page); await walk(90); const b = await used(page); console.log(`Đi 90 giây có tiếng bước chân: bộ nhớ ${a} → ${b} MB`);
  if (b - a > GROWS) why.push(`bộ nhớ tăng ${(b - a).toFixed(1)} MB sau 90 giây đi, mức cho phép ${GROWS}`);
  const h = await page.evaluate(() => ({ wait: __heard.wait.sort((a, b) => a - b), cost: __heard.cost.sort((a, b) => a - b) })), q = (l, k) => (l.length ? l[Math.floor((l.length - 1) * k)].toFixed(1) : '?');
  console.log(`Tiếng động: gọi ${h.cost.length} lần, phát ${h.wait.length} lần; từ lúc gọi tới lúc phát ${q(h.wait, 0.5)} ms, 95% ${q(h.wait, 0.95)} ms; mỗi lần gọi tốn ${q(h.cost, 0.5)} ms, 95% ${q(h.cost, 0.95)} ms`);
  if (h.wait.length < h.cost.length * 0.9 || h.cost.length < 100 || q(h.wait, 0.95) > 50) why.push('tiếng động thiếu hoặc trễ quá 50 ms');
  await click(page, R.music); for (let i = 0; i < 4; i++) await second(); await page.waitForTimeout(3000); const song = songs.find((x) => x.startsWith('2') && x.endsWith('bai-2.mp3')), bad = errors.filter((e) => /URL|music|mp3/i.test(e)); console.log('Chọn bài 2:', song || 'không tải', bad.join('; '));
  const sung = await page.evaluate(() => __heard.songs.map((a) => ({ file: a.src.split('/').pop(), paused: a.paused, at: +a.currentTime.toFixed(1) }))[0]); console.log('Nhạc đang chạy:', JSON.stringify(sung || null));
  if (!song || bad.length || !sung || sung.paused || !(sung.at > 0)) why.push('chọn bài nhạc 2 mà không có tiếng: ' + (bad[0] || 'không tải file'));
  // another window takes the turn: this one is silent, music and all, until you press its button
  const other = await page.context().newPage(), now = async () => { const n = await page.evaluate(() => __heard.wait.length); await walk(4); return page.evaluate((n) => [__heard.songs[0].paused, __heard.wait.length - n, document.querySelectorAll('.guard').length], n); };
  await other.goto(`${site.url}camera.js`); await other.evaluate(() => localStorage.setItem('langta.luot', String(Math.random()))); await page.waitForTimeout(300); const rests = await now();
  await page.click('.guard button'); await page.waitForTimeout(300); const back = await now(); console.log('Cửa sổ khác chơi [nhạc tắt, tiếng, lời nhắn]:', JSON.stringify(rests), 'bấm chơi tiếp:', JSON.stringify(back));
  if (!rests[0] || rests[1] || rests[2] !== 1 || back[0] || !back[1] || back[2]) why.push('hai cửa sổ: cửa sổ nghỉ còn tiếng, hoặc chơi tiếp mà không có tiếng'); await other.close();
  wrong.push(...errors); await close();
}
await browser.close(); site.close(); for (const e of [...new Set(wrong)].slice(0, 8)) why.push(`lỗi khi chạy: ${e}`);
for (const w of why) console.log('HỎNG ', w);
writeFileSync(`${out}/games.json`, JSON.stringify({ rows, why }, null, 1)); process.exit(why.length ? 1 : 0);
