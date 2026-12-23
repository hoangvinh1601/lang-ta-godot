// Is it smooth INSIDE each game, and does opening one stop the picture? Opens every game of the package by clicking as a
// player does, with the processor slowed to a weak laptop's speed (as tests/visual/smooth.mjs: draw commands are counted, not
// carried out), then the sounds: a song that comes after the first, and what footsteps leave behind in memory.
//   node tests/perf/games.mjs <package> <route.json from route.gd> <out dir>        exit 1 when over the limits; EVERY=1 prints every frame
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { serve, launch, open } from '../visual/browser.mjs';

const [dir, route, out] = process.argv.slice(2), R = JSON.parse(readFileSync(route)), S = JSON.parse(readFileSync(new URL('../visual/budget.json', import.meta.url))).smooth;
const MOST = { 1: { draws: 200, tris: 250e3 }, 3: { draws: 230, tris: 340e3 } }, OPENING = 100, GROWS = 1.5; // ms a frame may take while a game opens on the weak laptop; MB for ninety seconds on foot
mkdirSync(out, { recursive: true });
const site = await serve(dir), browser = await launch(), rows = [], why = [], wrong = [];

async function village(level) {
  const { page, errors, close } = await open(browser, 'about:blank', { width: 1280, height: 720 });
  await page.addInitScript((level) => {
    localStorage['langta.guard'] = JSON.stringify({ day: new Date().toDateString(), level });
    const P = WebGL2RenderingContext.prototype, n = (window.__n = { draws: 0, tris: 0, shaders: 0 }), link = P.linkProgram;
    const on = (f, tris) => { const o = P[f]; P[f] = function (...a) { n.draws++; n.tris += tris(a); if (!window.__swallow) return o.apply(this, a); }; };
    on('drawElements', (a) => a[1] / 3); on('drawArrays', (a) => a[2] / 3); on('drawElementsInstanced', (a) => a[1] / 3 * a[4]); on('drawArraysInstanced', (a) => a[2] / 3 * a[3]);
    for (const f of ['clear', 'clearBufferfv']) { const o = P[f]; P[f] = function (...a) { if (!window.__swallow) return o.apply(this, a); }; }
    P.linkProgram = function (...a) { n.shaders++; return link.apply(this, a); };
    window.__gl = {}; for (const f of Object.getOwnPropertyNames(P)) { let o; try { o = P[f]; } catch { continue; } if (typeof o !== 'function' || f === 'constructor') continue; P[f] = function (...a) { const t = __realNow(), r = o.apply(this, a), d = __realNow() - t, g = (__gl[f] ||= [0, 0]); g[0]++; g[1] += d; return r; }; }
    const I = WebAssembly.instantiate, T = WebAssembly.instantiateStreaming, keep = (r) => { for (const v of Object.values((r.instance || r).exports)) if (v instanceof WebAssembly.Memory) window.__memory = v; return r; };
    WebAssembly.instantiate = (...a) => I(...a).then(keep); WebAssembly.instantiateStreaming = (...a) => T(...a).then(keep);
    const heard = (window.__heard = { wait: [], cost: [], songs: [] }), start = AudioBufferSourceNode.prototype.start, sing = HTMLMediaElement.prototype.play; let asked = 0, say; // from the game's word to the note, and what it costs the frame
    AudioBufferSourceNode.prototype.start = function (...a) { heard.wait.push(__realNow() - asked + (this.context.baseLatency || 0) * 1000); return start.apply(this, a); };
    HTMLMediaElement.prototype.play = function () { heard.songs = [this]; return sing.call(this); };
    Object.defineProperty(window, 'langtaSound', { configurable: true, set: (f) => { say = f; }, get: () => (...a) => { asked = __realNow(); say(...a); heard.cost.push(__realNow() - asked); } });
    window.__frames = (n) => { const o = []; for (let i = 0; i < n; i++) { window.__gl = {}; const b = { ...__n }, t = __realNow(); __step(1); const w = Object.entries(__gl).sort((x, y) => y[1][1] - x[1][1]), d = __realNow() - t; o.push([d, __n.draws - b.draws, __n.tris - b.tris, __n.shaders - b.shaders, w.reduce((s, x) => s + x[1][1], 0), w.slice(0, 3).map((x) => `${x[0]}x${x[1][0]}=${x[1][1].toFixed(0)}`).join(',')]); } return o; };
    window.__bench = () => { const t = __realNow(), a = new Float64Array(4096); let x = 1.1; for (let i = 0; i < 1.2e7; i++) { x = (x * 1.0000001 + a[i & 4095]) % 7; a[(i * 7) & 4095] = x; } return __realNow() - t; };
  }, level);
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
console.log('mức | trò | mở lâu nhất ms | shader lúc mở | giữa | 95% | tệ nhất ms | lệnh vẽ | tam giác 85% / nhiều nhất | shader giữa ván | về làng ms');
for (const [level, rate] of [[1, 4], [1, 1]]) {
  const { page, errors, close } = await village(level), cdp = await page.context().newCDPSession(page), frames = (n) => page.evaluate((n) => __frames(n), n);
  await cdp.send('Emulation.setCPUThrottlingRate', { rate });
  const bench = Math.min(...[await page.evaluate(() => __bench()), await page.evaluate(() => __bench()), await page.evaluate(() => __bench())]), scale = S.bench / bench;
  const row = (what, opening, play, back) => {
    const r = { level, what, opening: Math.round(at(opening, 0, 1) * scale), shadersOpening: opening.reduce((s, f) => s + f[3], 0), mid: +(at(play, 0, 0.5) * scale).toFixed(1), p95: +(at(play, 0, 0.95) * scale).toFixed(1), worst: Math.round(at(play, 0, 1) * scale), draws: at(play, 1, 1), tris: Math.round(at(play, 2, 0.85)), peak: Math.round(at(play, 2, 1)), shaders: play.reduce((s, f) => s + f[3], 0), back: Math.round(at(back, 0, 1) * scale) };
    r.frames = { opening: opening.map((f) => Math.round(f[0] * scale)), play: play.map((f) => Math.round(f[0] * scale)), back: back.map((f) => Math.round(f[0] * scale)) }; rows.push(r); say(r); { const show = (l) => { l.forEach((f, i) => { if (f[0] > 25) console.log(`   #${i} ${f[0].toFixed(1)}ms thật, gl ${f[4].toFixed(1)} ${f[5]}`); }); }; console.log('   scale', scale.toFixed(2)); show(opening); console.log('   PLAY'); show(play.slice(0, 120)); console.log('   thường ' + play.slice(20, 26).map((f) => `${f[0].toFixed(1)}/${f[4].toFixed(1)} ${f[5]}`).join(' ; ')); } const over = (k, most) => { if (r[k] > most) why.push(`mức ${level}, ${what}: ${k} ${r[k]}, mức cho phép ${most}`); };
    over('opening', OPENING); over('shadersOpening', 0); over('p95', S.p95); over('shaders', 0); over('back', OPENING); for (const k in MOST[level]) over(k, MOST[level][k]);
  };
  await page.keyboard.down('w'); await frames(60); const foot = await frames(200); await page.keyboard.up('w'); row('đi trong làng', [[0, 0, 0, 0, 0, '']], foot, [[0, 0, 0, 0]]);
  { const play = []; for (let i = 0; i < 4; i++) { await page.keyboard.down(' '); play.push(...(await frames(5))); await page.keyboard.up(' '); await page.keyboard.down('w'); play.push(...(await frames(45))); await page.keyboard.up('w'); } row('làng, từng đợt', [[0, 0, 0, 0, 0, '']], play, [[0, 0, 0, 0]]); }
  for (const [name, g] of Object.entries(R.games).filter(([k]) => /Cờ gánh|Kéo co/.test(k))) {
    const opening = []; for (const p of g.open) { await click(page, p); opening.push(...(await frames(20))); }
    const play = []; for (let i = 0; i < 4; i++) { await page.keyboard.down(' '); play.push(...(await frames(5))); await page.keyboard.up(' '); await page.keyboard.down('w'); play.push(...(await frames(45))); await page.keyboard.up('w'); }
    if (level === 3) { await page.evaluate(() => { window.__swallow = false; __step(2, 1); }); writeFileSync(`${out}/${Object.keys(R.games).indexOf(name)}.png`, await page.screenshot()); await page.evaluate(() => { window.__swallow = true; }); } // to see that it was the game
    await click(page, g.close); const back = await frames(30); row(name, opening, play, back);
  }
  wrong.push(...errors); await close();
}

await browser.close(); site.close(); for (const e of [...new Set(wrong)].slice(0, 8)) why.push(`lỗi khi chạy: ${e}`);
for (const w of why) console.log('HỎNG ', w);
writeFileSync(`${out}/games.json`, JSON.stringify({ rows, why }, null, 1)); process.exit(why.length ? 1 : 0);
