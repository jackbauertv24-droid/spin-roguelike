// CI smoke test: load the exported web build in headless Chromium (portrait phone viewport),
// wait for the game to report its build stamp, fail on page/console errors, save a screenshot.
// Usage: node tools/smoke.mjs <url> <screenshot.png>
import { chromium } from 'playwright';

const [url, shot] = process.argv.slice(2);
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: 390, height: 693 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
const errors = [];
let stamp = null;
page.on('pageerror', e => errors.push('pageerror: ' + e.message));
page.on('console', m => {
  const t = m.text();
  console.log(`[console.${m.type()}] ${t}`);
  if (t.startsWith('BUILD ')) stamp = t.slice(6);
  if (m.type() === 'error' || /^(ERROR|SCRIPT ERROR):/.test(t)) errors.push(t);
});
await page.goto(url, { waitUntil: 'load' });
const t0 = Date.now();
while (!stamp && Date.now() - t0 < 60000 && errors.length === 0) await page.waitForTimeout(500);
await page.waitForTimeout(3000); // let a few frames render
await page.screenshot({ path: shot });
await browser.close();
console.log(`stamp=${stamp} errors=${errors.length} load_ms=${Date.now() - t0}`);
if (!stamp) errors.push('game never printed its BUILD stamp (did not start?)');
if (errors.length) { console.error('SMOKE FAILED:\n' + errors.join('\n')); process.exit(1); }
console.log('SMOKE OK');
