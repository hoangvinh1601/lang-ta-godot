// Is it smooth while you PLAY? Opens the build, walks about for a minute with the processor slowed to a weak laptop's
// speed and times the work of every frame. The draw commands are swallowed, so what is measured is the game's own work
// and not this machine's software drawing. The graphics card's share is held by the draws and tris limits; a real card
// still has to be tried by hand, on a machine whose owner agreed. The same file in both repos; what differs is in budget.json.
//   node tests/visual/smooth.mjs <build folder> <out dir> [seconds]        exit 1 when over the limits
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { serve, launch, open } from './browser.mjs';

const [dir, out, seconds = 60] = process.argv.slice(2), S = JSON.parse(readFileSync(new URL('budget.json', import.meta.url))).smooth;
mkdirSync(out, { recursive: true });
const site = await serve(dir), browser = await launch();
const { page, errors } = await open(browser, site.url + S.query, { width: 960, height: 540, saved: S.saved });
await page.waitForFunction(() => window.__step);
let ready = false; for (let i = 0; i < 900 && !ready; i++) { ready = await page.evaluate(([q, c]) => { __step(2, 0); const b = c && document.querySelector(c); if (c && (!b || b.disabled)) return false; try { if (!eval(q)) return false; } catch { return false; } if (b) b.click(); return true; }, [S.ready, S.click]); await page.waitForTimeout(50); }
const why = ready ? [] : ['không mở được game'];
for (const key of S.keys ?? []) { await page.keyboard.press(key); await page.evaluate(() => __step(40, 10)); } // past the title
await page.evaluate(() => __step(180, 2)); writeFileSync(`${out}/man-ban-xuat.png`, await page.screenshot());
await page.evaluate(() => {
  const P = WebGL2RenderingContext.prototype, n = (window.__n = { shaders: 0, uploads: 0 }), link = P.linkProgram, tex = P.texImage2D;
  for (const f of ['drawElements', 'drawArrays', 'drawElementsInstanced', 'drawArraysInstanced', 'clear', 'clearBufferfv']) P[f] = () => {};
  P.linkProgram = function (...a) { n.shaders++; return link.apply(this, a); }; P.texImage2D = function (...a) { n.uploads++; return tex.apply(this, a); };
  addEventListener('webglcontextlost', () => { window.__lost = true; }, true); __step(30, 30);
  window.__bench = () => { const t = __realNow(), a = new Float64Array(4096); let x = 1.1; for (let i = 0; i < 1.2e7; i++) { x = (x * 1.0000001 + a[i & 4095]) % 7; a[(i * 7) & 4095] = x; } return __realNow() - t; };
});
const cdp = await page.context().newCDPSession(page); await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
const bench = Math.min(...[await page.evaluate(() => __bench()), await page.evaluate(() => __bench()), await page.evaluate(() => __bench())]), scale = S.bench / bench; // every checking machine counts as the same weak laptop
const times = []; let key = '', k = 0, left = 0;
for (let s = 0; s < seconds; s++) {
  if (!left) { if (key) await page.keyboard.up(key); [key, left] = S.walk[k++ % S.walk.length]; await page.keyboard.down(key); }
  left--;
  times.push(...(await page.evaluate(() => { const o = []; for (let i = 0; i < 60; i++) { const t = __realNow(); __step(1); o.push(__realNow() - t); } return o; })).map((t) => t * scale));
}
const { shaders, uploads, lost } = await page.evaluate(() => ({ ...__n, lost: !!window.__lost })); await browser.close(); site.close();
const sorted = [...times].sort((a, b) => a - b), p95 = sorted[Math.floor(sorted.length * 0.95)], worst = sorted.at(-1), mid = sorted[sorted.length >> 1], late = times.filter((t) => t > S.worst).length;
if (p95 > S.p95) why.push(`95% khung hình cần tới ${p95.toFixed(0)} ms, mức cho phép ${S.p95}`);
if (late > S.late) why.push(`${late} khung hình quá ${S.worst} ms, mức cho phép ${S.late}`);
if (shaders > S.shaders) why.push(`${shaders} shader phải biên dịch giữa lúc chơi, mức cho phép ${S.shaders}: mỗi cái là một lần khựng`);
if (lost) why.push('mất đồ họa'); why.push(...errors.slice(0, 8).map((e) => `lỗi khi chạy: ${e}`));
const row = { frames: times.length, mid: +mid.toFixed(1), p95: +p95.toFixed(1), worst: +worst.toFixed(0), late, shaders, uploads, scale: +scale.toFixed(2), why };
writeFileSync(`${out}/smooth.json`, JSON.stringify(row, null, 1));
console.log(`Đi quanh làng ${seconds} giây, máy yếu giả lập: giữa ${row.mid} ms, 95% ${row.p95} ms, tệ nhất ${row.worst} ms; ${shaders} shader và ${uploads} ảnh nạp giữa lúc chơi (hệ số máy ${row.scale})`);
for (const w of why) console.log('HỎNG ', w);
process.exit(why.length ? 1 : 0);
