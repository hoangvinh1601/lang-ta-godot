// A real browser for the picture tests, with a clock the test owns: the game only moves when step() says so, so the
// same code always gives the same picture. No graphics card needed (SwiftShader draws WebGL2 in software).
import { chromium } from 'playwright';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { extname, join } from 'node:path';

const ROOT = join(import.meta.dirname, '../..');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.wasm': 'application/wasm', '.gltf': 'model/gltf+json' };
const MODULES = join(ROOT, 'node_modules/three');

export async function serve(dir = ROOT) {
  const s = createServer(async (q, r) => {
    const p = decodeURIComponent(new URL(q.url, 'http://x').pathname), f = join(dir, p.endsWith('/') ? p + 'index.html' : p);
    try { const b = await readFile(f); r.writeHead(200, { 'content-type': TYPES[extname(f)] || 'application/octet-stream' }); r.end(b); } catch { r.writeHead(404); r.end(); }
  });
  await new Promise((ok) => s.listen(0, ok));
  return { url: `http://localhost:${s.address().port}/`, close: () => s.close() };
}

export const launch = () => chromium.launch({ executablePath: process.env.CHROMIUM || undefined, args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });

function ownClock() {
  let now = 0, seed = 7, id = 0; const queue = new Map(), start = Date.parse('2026-01-01T08:00:00Z');
  window.__realNow = performance.now.bind(performance); performance.now = () => now; Date.now = () => start + now;
  Math.random = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  window.requestAnimationFrame = (f) => { queue.set(++id, f); return id; }; window.cancelAnimationFrame = (i) => queue.delete(i);
  const later = new Map(), real = window.setTimeout.bind(window), unreal = window.clearTimeout.bind(window); let tid = 1e9; // notes that vanish after 2 seconds: seconds of the game's clock too
  window.setTimeout = (f, d = 0, ...a) => { if (!(d >= 100) || typeof f !== 'function') return real(f, d, ...a); later.set(++tid, [now + d, () => f(...a)]); return tid; };
  window.clearTimeout = (i) => { if (!later.delete(i)) unreal(i); };
  window.__box = () => (o) => { // an object's box in the world, from its meshes' own boxes (three.js is not a global here)
    let out = null; o.updateWorldMatrix(true, true);
    o.traverse((m) => {
      if (!m.visible || !m.geometry?.attributes.position?.count) return;
      if (!m.geometry.boundingBox) m.geometry.computeBoundingBox();
      const each = (mat) => { const b = m.geometry.boundingBox.clone().applyMatrix4(mat); if (out) out.union(b); else out = b; };
      if (m.isInstancedMesh) { const a = m.matrixWorld.clone(); for (let i = 0; i < m.count; i++) { m.getMatrixAt(i, a); each(a.premultiply(m.matrixWorld)); } } else each(m.matrixWorld);
    });
    return out;
  };
  window.__step = (n, draw = 1) => { // n frames of 1/60 s, only the last ones drawn
    for (let i = 0; i < n; i++) { window.__quiet = i < n - draw; now += 1000 / 60; for (const [k, [t, f]] of [...later]) if (t <= now) { later.delete(k); f(); } const due = [...queue.values()]; queue.clear(); for (const f of due) f(now); }
    window.__quiet = false;
  };
}

// The page, its errors, and three.js from node_modules (same version as the CDN) with one line added: remember who drew last.
export async function open(browser, url, { clock = true, width = 1280, height = 720, touch = false, saved = {} } = {}) {
  const ctx = await browser.newContext({ viewport: { width, height }, hasTouch: touch }), page = await ctx.newPage(), errors = [];
  page.on('pageerror', (e) => errors.push(`${e.message}`)); page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  page.on('requestfailed', (r) => errors.push(`không tải được ${r.url()}`)); page.on('response', (r) => r.status() >= 400 && !r.url().endsWith('favicon.ico') && errors.push(`${r.status()} ${r.url()}`));
  await page.route('**/favicon.ico', (r) => r.fulfill({ status: 204 }));
  await page.route('https://cdn.jsdelivr.net/npm/three@*/**', async (r) => {
    const f = join(MODULES, new URL(r.request().url()).pathname.replace(/^\/npm\/three@[^/]+/, ''));
    if (!existsSync(f)) return r.abort();
    let body = await readFile(f, 'utf8');
    if (f.endsWith('three.module.js')) body = body.replace('this.render = function ( scene, camera ) {', 'this.render = function ( scene, camera ) { if ( globalThis.__quiet ) return; globalThis.__drawn = { renderer: this, scene, camera };');
    r.fulfill({ contentType: 'text/javascript', headers: { 'access-control-allow-origin': '*' }, body });
  });
  if (clock) await page.addInitScript(ownClock);
  await page.addInitScript((o) => { for (const k in o) localStorage.setItem(k, o[k]); }, saved);
  await page.goto(url);
  return { page, errors, close: () => ctx.close() };
}
