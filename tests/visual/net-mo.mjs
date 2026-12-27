// How long until you can go in, first and second visit, on 4G at 9 Mbps with 60 ms (branch do-net only): net-mo.mjs <package>
import http from 'node:http'; import { gzipSync } from 'node:zlib'; import { readFile } from 'node:fs/promises'; import { extname, join } from 'node:path'; import { launch } from './browser.mjs';
const root = process.argv[2], T = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.mp3': 'audio/mpeg' }, kept = new Map(); let bytes = 0; const by = {};
const server = http.createServer(async (q, r) => { const p = decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html'); try { if (!kept.has(p)) { const b = await readFile(join(root, p)); kept.set(p, /png|mp3/.test(p) ? [b] : [gzipSync(b, { level: 6 }), 'gzip']); } const [b, z] = kept.get(p); if (q.headers['if-none-match']) { r.writeHead(304, { etag: '"a"', 'cache-control': 'max-age=600' }); return r.end(); } bytes += b.length; by[p] = b.length; r.writeHead(200, { 'content-type': T[extname(p)] || 'application/octet-stream', 'content-length': b.length, etag: '"a"', 'cache-control': 'max-age=600', ...(z ? { 'content-encoding': z } : {}) }); r.end(b); } catch { r.writeHead(404); r.end(); } });
await new Promise((ok) => server.listen(0, ok)); for (const f of ['/index.wasm', '/index.pck']) await fetch(`http://localhost:${server.address().port}${f}`); // packed before the clock runs
const browser = await launch();
for (let k = 0; k < 2; k++) {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 720 } }), out = [];
  for (const visit of ['lần đầu', 'lần sau']) {
    const page = await ctx.newPage(), marks = []; page.on('crash', () => console.log('trang sập')); page.on('pageerror', (e) => console.log('lỗi trang', String(e.stack).slice(0, 600))); page.on('console', (c) => c.type() === 'error' && console.log('lỗi', c.text().slice(0, 600))); page.on('console', (c) => c.text().startsWith('T ') && marks.push(c.text().slice(2))); const cdp = await ctx.newCDPSession(page); await cdp.send('Network.enable'); await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 60, downloadThroughput: 9e6 / 8, uploadThroughput: 3e6 / 8 });
    bytes = 0; const t = Date.now(); await page.goto(`http://localhost:${server.address().port}/`); await page.waitForFunction(() => window.langtaOpen, null, { timeout: 120000, polling: 100 }); out.push(`${visit} ${((Date.now() - t) / 1000).toFixed(1)} giây, ${(bytes / 1e6).toFixed(1)} MB (${marks.join(', ')})`); if (process.argv[3] && visit === 'lần sau') await page.screenshot({ path: process.argv[3] }); await page.close();
  }
  console.log('Mở', out.join('; ')); await ctx.close();
}
console.log(JSON.stringify(Object.fromEntries(Object.entries(by).sort((a, b) => b[1] - a[1]).slice(0, 6)))); await browser.close(); server.close();
