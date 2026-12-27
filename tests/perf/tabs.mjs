// Two tabs of the package, as a player opens them: work done in one is still there after going back to the other. And a save
// from a version that kept it in Godot's own files is found.
//   node tests/perf/tabs.mjs <package> <route.json from route.gd>        exit 1 when something is lost
import { readFileSync } from 'node:fs';
import { serve, launch, ownClock } from '../visual/browser.mjs';

const [dir, route] = process.argv.slice(2), R = JSON.parse(readFileSync(route)), site = await serve(dir), browser = await launch(), wrong = [];
const is = (got, want, what) => { const ok = JSON.stringify(got) === JSON.stringify(want); console.log(ok ? 'ok   ' : 'HỎNG ', what, JSON.stringify(got)); if (!ok) wrong.push(what); };
// Nothing is drawn once the village is open: only the save is looked at. A player who has been here before stands in the village
let tabs = 0;
async function tab(ctx, enters = 2) {
  const page = await ctx.newPage(); page.on('pageerror', (e) => wrong.push(e.message)); await page.addInitScript(ownClock); await page.addInitScript((n) => { while (n--) Math.random(); for (const f of ['drawElements', 'drawArrays', 'drawElementsInstanced', 'drawArraysInstanced', 'clear', 'clearBufferfv']) { const P = WebGL2RenderingContext.prototype, o = P[f]; P[f] = function (...a) { if (!window.langtaOpen) return o.apply(this, a); }; } }, ++tabs); await page.goto(site.url); await into(page, enters); return page;
}
async function into(page, enters = 2) {
  for (let i = 0; !(await page.evaluate(() => { globalThis.__step?.(2, 0); return !!window.langtaOpen; }).catch(() => false)); i++) { if (i > 900) throw new Error('không mở được game'); await page.waitForTimeout(50); }
  for (let i = 0; i < enters; i++) { await page.keyboard.press('Enter'); await run(page, 0.7); }
}
const run = (page, secs) => page.evaluate((n) => __step(n, 0), Math.round(secs * 60));
const hold = async (page, key, secs) => { await page.keyboard.down(key); await run(page, secs); await page.keyboard.up(key); await run(page, 0.1); };
const click = async (page, [x, y]) => { await page.mouse.move(x, y); await page.mouse.down(); await run(page, 0.05); await page.mouse.up(); await run(page, 0.5); };
const life = (page) => page.evaluate(async () => {
  const text = localStorage['langta-godot.life']; if (text) return JSON.parse(text);
  const db = await new Promise((ok) => { const q = indexedDB.open('/userfs'); q.onsuccess = () => ok(q.result); }), all = db.transaction('FILE_DATA').objectStore('FILE_DATA'), ask = (q) => new Promise((ok) => { q.onsuccess = () => ok(q.result); });
  const key = (await ask(all.getAllKeys())).find((k) => k.endsWith('/life.json')); return key ? JSON.parse(new TextDecoder().decode((await ask(all.get(key))).contents)) : null;
});
const whole = async (page) => { for (const p of R.games['Kéo co'].open) await click(page, p); for (let i = 0; i < 300 && (i % 10 || !(await life(page))?.played); i++) { await hold(page, 'Space', 0.05); await run(page, 0.33); if (i % 10 === 9) await page.waitForTimeout(200); } }; // a match to its end, which the save counts: pulling at every moment also finds the two right ones it waits for, then the clock ends it
const match = async (page) => { const way = R.games['Caro giấy']; for (const p of way.open) await click(page, p); await click(page, way.close); await page.waitForTimeout(400); await run(page, 0.5); await page.waitForTimeout(400); }; // in and out of a game: the village reads its save and writes it
const fresh = async () => { const ctx = await browser.newContext({ viewport: { width: 1280, height: 720 } }); return ctx; };
const front = async (page) => { await page.waitForSelector('.guard'); await page.click('.guard button'); }; // the one that rests says so, and goes on at a press

{ const ctx = await fresh(), a = await tab(ctx); await a.evaluate(() => { window.same = true; });
  const b = await tab(ctx); await front(a); is(await a.evaluate(() => window.same === true), true, 'thẻ kia chưa chơi gì: thẻ này chạy tiếp, không mở lại');
  await front(b); await whole(b); is((await life(b)).played, 1, 'thẻ hai chơi hết một ván'); await b.close(); // at once: nothing may still be on its way
  await front(a); for (let i = 0; i < 60 && (await a.evaluate(() => window.same === true).catch(() => true)); i++) await a.waitForTimeout(100); await into(a); await match(a); // it opens again by itself, or (the fault) goes on as it was
  is((await life(a)).played, 1, 'về thẻ một, vào trò rồi ra: ván đã chơi còn nguyên'); await ctx.close(); }
{ const ctx = await fresh(), a = await tab(ctx); // as a version before 0.19 left it: files in Godot's own store, nothing on the page
  await a.evaluate(async () => {
    localStorage.clear(); const db = await new Promise((ok) => { const q = indexedDB.open('/userfs'); q.onsuccess = () => ok(q.result); }), t = db.transaction('FILE_DATA', 'readwrite'), all = t.objectStore('FILE_DATA'), at = '/userfs/godot/app_userdata/Làng Ta'.split('/');
    for (let i = 3; i <= at.length; i++) all.put({ timestamp: new Date(), mode: 0o40777 }, at.slice(0, i).join('/'));
    all.put({ timestamp: new Date(), mode: 0o100666, contents: new TextEncoder().encode('{"xu":77,"bag":{}}') }, `${at.join('/')}/life.json`); await new Promise((ok) => { t.oncomplete = ok; });
  });
  await a.close(); const b = await tab(ctx); is((await life(b)).xu, 77, 'bản lưu của phiên bản trước vẫn đọc được, xu'); await ctx.close(); }
{ const ctx = await fresh(), a = await tab(ctx, 1), cdp = await ctx.newCDPSession(a); await click(a, [860, 103]); await a.keyboard.press('End'); // who comes for the first time gives a name: letters with their marks as the two kinds of keyboard helpers send them
  for (const key of ' Hưởng') { await a.evaluate((key) => document.querySelector('canvas').dispatchEvent(new KeyboardEvent('keydown', { key, code: '', bubbles: true, cancelable: true })), key); await run(a, 0.05); } // one key that is the letter
  await a.keyboard.press('Space'); await run(a, 0.05); for (const text of ['e', 'ê', 'ễ']) { await cdp.send('Input.imeSetComposition', { text, selectionStart: 1, selectionEnd: 1 }); await run(a, 0.05); } await cdp.send('Input.insertText', { text: 'ễ' }); await run(a, 0.1); // a letter made under your eyes
  await click(a, [850, 676]); await run(a, 0.5); is(await a.evaluate(() => JSON.parse(localStorage['langta-godot.avatar'] || '{}').name), 'Bạn Hưởng ễ', 'gõ tên có dấu'); await ctx.close(); }
await browser.close(); site.close(); process.exit(wrong.length ? 1 : 0);
