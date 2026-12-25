// The browser build at the player's screen: a picture, and what it holds on the graphics card (branch do-net only)
import { createRequire } from 'node:module'; import http from 'node:http'; import { readFile } from 'node:fs/promises'; import { extname, join } from 'node:path'; import { writeFileSync } from 'node:fs';
const [root, out, name] = process.argv.slice(2), puppeteer = createRequire(join(import.meta.dirname, 'x.js'))('puppeteer-core');
const T = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' }, server = http.createServer(async (q, r) => { const p = q.url.split('?')[0]; try { const b = await readFile(join(root, p === '/' ? 'index.html' : p)); r.writeHead(200, { 'content-type': T[extname(p) || '.html'] || 'application/octet-stream' }); r.end(b); } catch { r.writeHead(404); r.end(); } });
await new Promise((ok) => server.listen(0, ok)); const browser = await puppeteer.launch({ executablePath: process.env.CHROMIUM, headless: 'shell', protocolTimeout: 180000, defaultViewport: { width: 1536, height: 864, deviceScaleFactor: 1.25 }, args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--mute-audio'] });
for (const level of [1, 3]) {
  const page = await browser.newPage(); page.on('pageerror', (e) => console.log('LỖI', e.message)); page.on('console', (m) => /ERROR|INVALID/i.test(m.text()) && console.log('LỖI', m.text().slice(0, 200)));
  await page.evaluateOnNewDocument((level) => {
    localStorage['langta.guard'] = JSON.stringify({ day: new Date().toDateString(), level }); localStorage['langta-godot.avatar'] = '{"name":"An"}';
    const G = WebGL2RenderingContext.prototype, held = new Map(), size = (f) => ({ 0x8058: 4, 0x8C43: 4, 0x88F0: 4, 0x81A6: 4, 0x8059: 4, 0x881A: 8, 0x8229: 1, 0x8CAC: 4, 0x1908: 4 }[f] || 4); let rb = null, tx = {}; window.__held = held;
    const on = (n, f) => { const o = G[n]; G[n] = function (...a) { f(a); return o.apply(this, a); }; };
    on('bindRenderbuffer', (a) => { rb = a[1]; }); on('bindTexture', (a) => { tx[a[0]] = a[1]; }); on('deleteTexture', (a) => held.delete(a[0])); on('deleteRenderbuffer', (a) => held.delete(a[0]));
    on('renderbufferStorage', (a) => held.set(rb, [`rb ${a[2]}x${a[3]}`, size(a[1]) * a[2] * a[3]])); on('renderbufferStorageMultisample', (a) => held.set(rb, [`rb ${a[3]}x${a[4]} x${a[1]}`, size(a[2]) * a[3] * a[4] * Math.max(1, a[1])]));
    on('texImage2D', (a) => { if (a.length > 8 && a[1] === 0) held.set(tx[a[0]], [`tex ${a[3]}x${a[4]}`, size(a[2]) * a[3] * a[4]]); }); on('texStorage2D', (a) => held.set(tx[a[0]], [`tex ${a[3]}x${a[4]}`, size(a[2]) * a[3] * a[4]]));
  }, level);
  await page.goto(`http://localhost:${server.address().port}/`); await page.evaluate(() => { langtaGuard.hold = true; });
  await page.waitForFunction(() => window.langtaOpen, { timeout: 150000 }); await new Promise((r) => setTimeout(r, 4000)); await page.keyboard.press('Enter'); await new Promise((r) => setTimeout(r, 9000));
  const all = await page.evaluate(() => [...__held.values()]); const big = all.filter((a) => a[1] > 1.5e6).map(([n, b]) => `${n}=${(b / 1e6).toFixed(0)}`); console.log(`${name} mức ${level}: giữ ${(all.reduce((s, a) => s + a[1], 0) / 1e6).toFixed(0)} MB; lớn: ${big.join(', ')}`);
  writeFileSync(`${out}/${name}-web-muc${level}.png`, await page.screenshot()); await page.close();
}
await browser.close(); server.close();
