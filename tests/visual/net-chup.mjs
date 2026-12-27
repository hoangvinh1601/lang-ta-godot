// The words and signs of the page's own engine: settings and the name field, typed in (branch do-net only): net-chup.mjs <package> <out>
import { serve, launch } from './browser.mjs';
const [dir, out] = process.argv.slice(2), site = await serve(dir), browser = await launch();
for (const [hash, size] of [['cai', [1280, 720]], ['nguoi', [1280, 720]], ['cai', [390, 844]]]) {
  const page = await browser.newPage({ viewport: { width: size[0], height: size[1] } }); page.on('console', (c) => c.type() === 'error' && console.log(c.text().slice(0, 300)));
  await page.goto(`${site.url || site}#${hash}`); await page.waitForFunction(() => window.langtaOpen, null, { timeout: 120000, polling: 200 }); await page.waitForTimeout(3000);
  if (hash === 'nguoi') { await page.mouse.click(860, 139); await page.waitForTimeout(800); await page.keyboard.type(' Nguyễn Thị Hưởng', { delay: 60 }); await page.waitForTimeout(1500); }
  if (hash === 'cai' && size[0] > 600) { await page.screenshot({ path: `${out}-cai.png` }); await page.mouse.click(640, 293); await page.waitForTimeout(1500); await page.screenshot({ path: `${out}-chon.png` }); }
  else await page.screenshot({ path: `${out}-${hash}-${size[0]}.png` });
  await page.close();
}
await browser.close(); site.close();
