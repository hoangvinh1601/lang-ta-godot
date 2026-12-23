// Plays the village in a headless browser and counts what each frame asks of the machine. It fails when play gets
// heavier. Counts, not frame rates: this browser draws without a graphics card, so its speed says nothing about a
// player's, but draw calls, shaders built while walking and calls that wait for the graphics card are the same everywhere.
//   CHROMIUM=/path/to/chromium node tests/perf/play.mjs web|godot <folder to serve> [folder with node_modules/three]
//   LEVEL=1 plays at the light level every first visit and every weak machine gets (default 3: the full look).
// Needs puppeteer-core (and three@0.170.0 for the web build when the CDN is out of reach). The same file is in both repos.
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, join, resolve } from 'node:path';
import { createRequire } from 'node:module';

const [kind, root, mods = process.cwd()] = process.argv.slice(2);
const puppeteer = createRequire(join(resolve(mods), 'x.js'))('puppeteer-core');
// budget at the top level: about a tenth above what was measured on 23/12/2026
const BUDGET = {
  web: { draws: 200, tris: 330e3, peak: 430e3, programsInPlay: 0, waits: 0, canvases: 0, uploadKB: 60, jsMs: 40, opening: 400 },
  godot: { draws: 230, tris: 340e3, peak: 440e3, programsInPlay: 0, waits: 0, canvases: 0, uploadKB: 90, jsMs: 40, opening: 420 },
}[kind];
const LEVEL = +(process.env.LEVEL ?? 3), LIGHT = { web: { draws: 160, tris: 200e3, peak: 305e3 }, godot: { draws: 190, tris: 210e3, peak: 320e3 } }[kind]; // a weak machine is comfortable with about 200 draws and 250,000 triangles a frame. Only ever lower these
if (LEVEL < 2) Object.assign(BUDGET, LIGHT);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.wasm': 'application/wasm', '.svg': 'image/svg+xml' };
const server = http.createServer(async (q, r) => {
  const p = decodeURIComponent(q.url.split('?')[0]);
  try { const b = await readFile(join(root, p.endsWith('/') ? p + 'index.html' : p)); r.writeHead(200, { 'content-type': TYPES[extname(p) || '.html'] || 'application/octet-stream' }); r.end(b); } catch { r.writeHead(404); r.end(); }
});
await new Promise((ok) => server.listen(0, ok));
const browser = await puppeteer.launch({ executablePath: process.env.CHROMIUM, headless: 'shell', protocolTimeout: 180000, defaultViewport: { width: 320, height: 181, deviceScaleFactor: 1.25 }, args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--mute-audio'] });
const page = await browser.newPage(), errors = [], sleep = (ms) => new Promise((r) => setTimeout(r, ms));
page.on('pageerror', (e) => errors.push(e.message));
await page.setRequestInterception(true);
page.on('request', async (q) => {
  const three = q.url().match(/npm\/three@[\d.]+\/(.*)$/);
  if (three) { try { return q.respond({ status: 200, contentType: 'text/javascript', headers: { 'access-control-allow-origin': '*' }, body: await readFile(join(mods, 'node_modules/three', three[1])) }); } catch { /* use the CDN */ } }
  q.continue();
});
await page.evaluateOnNewDocument((level) => {
  localStorage['langta.guard'] = JSON.stringify({ day: new Date().toDateString(), level });
  const G = WebGL2RenderingContext.prototype, n = { draws: 0, tris: 0, up: 0, programs: 0, waits: 0, canvases: 0 }, frames = (window.perfFrames = []);
  const on = (name, f) => { const o = G[name]; G[name] = function (...a) { f(a); return o.apply(this, a); }; };
  on('drawElements', (a) => { n.draws++; n.tris += a[1] / 3; }); on('drawArrays', (a) => { n.draws++; n.tris += a[2] / 3; });
  on('drawElementsInstanced', (a) => { n.draws++; n.tris += a[1] / 3 * a[4]; }); on('drawArraysInstanced', (a) => { n.draws++; n.tris += a[2] / 3 * a[3]; });
  on('bufferData', (a) => { n.up += a[4] || (typeof a[1] === 'number' ? a[1] : a[1]?.byteLength) || 0; }); on('bufferSubData', (a) => { n.up += a[4] || a[2]?.byteLength || 0; });
  on('linkProgram', () => { n.programs++; });
  for (const w of ['readPixels', 'finish', 'getBufferSubData', 'getParameter']) on(w, () => { n.waits++; }); // each one stops the processor until the graphics card has caught up
  const wide = Object.getOwnPropertyDescriptor(HTMLCanvasElement.prototype, 'width'); // a display at 125% and an odd height: the page once made its canvas again every frame there
  Object.defineProperty(HTMLCanvasElement.prototype, 'width', { get: wide.get, set(v) { if (this.isConnected) n.canvases++; wide.set.call(this, v); } });
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (f) => raf((t) => { const was = { ...n }, s = performance.now(); f(t); if (n.draws > was.draws || n.programs > was.programs) frames.push({ ms: performance.now() - s, draws: n.draws - was.draws, tris: n.tris - was.tris, up: n.up - was.up, programs: n.programs - was.programs, canvases: n.canvases - was.canvases, waits: n.waits - was.waits }); });
}, LEVEL);
await page.goto(`http://localhost:${server.address().port}/`);
await page.evaluate(() => { window.langtaGuard.hold = true; }); // keep the full look: without a graphics card it would step down at once
if (kind === 'web') {
  await page.waitForFunction(() => !document.querySelector('#enter').disabled, { timeout: 60000 });
  await page.evaluate(() => document.querySelector('#enter').click()); await sleep(300);
  await page.evaluate(() => document.querySelector('#creator .done')?.click()); await sleep(2500);
} else { await page.waitForFunction(() => window.langtaOpen, { timeout: 90000 }); await sleep(500); for (const k of [1, 2]) { const n = await page.evaluate(() => perfFrames.length); await page.keyboard.press('Enter'); await page.waitForFunction((n) => perfFrames.length > n + 15, { timeout: 60000 }, n); } } // the title, then who you are: counted in frames, for a slow machine draws few in a second
const opening = await page.evaluate(() => perfFrames.length);
const key = (type, code) => page.evaluate((type, code) => { const to = document.querySelector('#village') ? window : document.querySelector('canvas'); to.dispatchEvent(new KeyboardEvent(type, { code, key: code.slice(-1).toLowerCase(), bubbles: true })); }, type, code);
for (const [code, ms] of [['KeyW', 9000], ['KeyD', 3500], ['KeyV', 1500], ['KeyV', 500], ['KeyA', 3500]]) { await key('keydown', code); await sleep(ms); await key('keyup', code); } // on foot, along the houses, through your own eyes and back
const all = await page.evaluate(() => perfFrames), play = all.slice(opening), at = (k, q) => play.map((f) => f[k]).sort((a, b) => a - b)[Math.floor((play.length - 1) * q)], sum = (k) => play.reduce((s, f) => s + f[k], 0);
// tris: a frame of walking outdoors (in a room next to nothing is drawn), the lighter of each two in a row, so that a slow machine, with fewer frames between two shadows, counts the same. peak: the one frame every five metres that also draws the shadows anew
const walk = play.slice(1).map((f, i) => (f.tris < play[i].tris ? f : play[i])).filter((f) => f.draws > 60).map((f) => f.tris).sort((a, b) => a - b);
const got = { draws: at('draws', 1), tris: Math.round(walk[Math.floor(walk.length * 0.85)]), peak: Math.round(at('tris', 1)), programsInPlay: sum('programs'), waits: sum('waits'), canvases: sum('canvases'), uploadKB: Math.round(at('up', 0.5) / 1024), jsMs: +at('ms', 0.95).toFixed(1), opening: Math.max(...all.slice(0, opening).map((f) => f.draws)) };
await browser.close(); server.close();
let bad = errors.length > 0; for (const e of errors) console.log('ERROR', e);
for (const k in got) { const over = got[k] > BUDGET[k]; bad ||= over; console.log(`${over ? 'FAIL' : 'ok  '} ${k}: ${got[k]} (at most ${BUDGET[k]})`); }
console.log(`${play.length} frames of play at level ${LEVEL}`); process.exit(bad || play.length < 15 ? 1 : 0);
