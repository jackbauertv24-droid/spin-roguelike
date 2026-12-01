// Automated mobile playtest: load the exported web build in headless Chromium (portrait phone viewport),
// play a touch-only session (slingshot launches, parry tap, 10 s active play, run completion, SPIN AGAIN),
// save an ordered screenshot storyboard and <outdir>/playtest.json, and fail on page/Godot errors.
// Usage: node tools/playtest.mjs <url> <outdir>
import fs from 'node:fs/promises';
import path from 'node:path';
import { chromium } from 'playwright';

const DESIGN_W = 720;
const DESIGN_H = 1280;
const VIEWPORT = { width: 390, height: 693 };
const DEVICE_SCALE_FACTOR = 2;
const BOOT_TIMEOUT_MS = Number(process.env.PLAYTEST_BOOT_TIMEOUT_MS || 60_000);
const MAX_END_WAIT_MS = Number(process.env.PLAYTEST_MAX_WAIT_MS || 130_000);

const [url, outdir] = process.argv.slice(2);
if (!url || !outdir) {
  console.error('Usage: node tools/playtest.mjs <url> <outdir>');
  process.exit(1);
}

await fs.mkdir(outdir, { recursive: true });

const runStartedMs = Date.now();
const startedAt = new Date(runStartedMs).toISOString();
const relMs = () => Date.now() - runStartedMs;
const nowIso = () => new Date().toISOString();

const consoleLogs = [];
const errors = [];
const actions = [];
const screenshots = [];

let stamp = null;
let loadMs = null;
let consoleEndHint = null;
let canvasMappingSample = null;
let shotOverheadMs = 0;

function recordAction(type, detail = {}) {
  const entry = { type, atMs: relMs(), timestamp: nowIso(), ...detail };
  actions.push(entry);
  return entry;
}

/**
 * Map 720x1280 virtual design coordinates to page CSS coordinates using the live <canvas>
 * bounding box. Supports both HTML-level letterboxing (canvas_resize_policy=1) and adaptive
 * full-viewport canvas scaling (canvas_resize_policy=2 in export_presets.cfg).
 */
function mapDesignToPage(vx, vy, box) {
  const scale = Math.min(box.width / DESIGN_W, box.height / DESIGN_H);
  const offsetX = box.x + (box.width - DESIGN_W * scale) / 2;
  const offsetY = box.y + (box.height - DESIGN_H * scale) / 2;
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  const x = Math.round(clamp(offsetX + vx * scale, box.x + 1, box.x + box.width - 1) * 100) / 100;
  const y = Math.round(clamp(offsetY + vy * scale, box.y + 1, box.y + box.height - 1) * 100) / 100;
  return { x, y, scale, offsetX, offsetY };
}

async function getCanvasBox(page) {
  const box = await page.locator('canvas').first().boundingBox().catch(() => null);
  if (!box || box.width <= 0 || box.height <= 0) {
    return { x: 0, y: 0, width: VIEWPORT.width, height: VIEWPORT.height, fallback: true };
  }
  return box;
}

async function touchTap(cdp, page, vx, vy, label, holdMs = 55) {
  const box = await getCanvasBox(page);
  const pt = mapDesignToPage(vx, vy, box);
  canvasMappingSample ??= { box, scale: pt.scale, offsetX: pt.offsetX, offsetY: pt.offsetY };

  await cdp.send('Input.dispatchTouchEvent', {
    type: 'touchStart',
    touchPoints: [{ x: pt.x, y: pt.y, radiusX: 2, radiusY: 2, force: 1, id: 0 }],
  });
  await page.waitForTimeout(holdMs);
  await cdp.send('Input.dispatchTouchEvent', {
    type: 'touchEnd',
    touchPoints: [],
  });

  recordAction('touch_tap', {
    label,
    virtual: { x: vx, y: vy },
    page: { x: pt.x, y: pt.y },
    holdMs,
  });
}

async function touchDrag(cdp, page, fromV, toV, label, { steps = 8, stepMs = 16, preReleaseMs = 24 } = {}) {
  const box = await getCanvasBox(page);
  const start = mapDesignToPage(fromV.x, fromV.y, box);
  const end = mapDesignToPage(toV.x, toV.y, box);
  canvasMappingSample ??= { box, scale: start.scale, offsetX: start.offsetX, offsetY: start.offsetY };

  await cdp.send('Input.dispatchTouchEvent', {
    type: 'touchStart',
    touchPoints: [{ x: start.x, y: start.y, radiusX: 2, radiusY: 2, force: 1, id: 0 }],
  });
  for (let i = 1; i <= steps; i++) {
    await page.waitForTimeout(stepMs);
    const t = i / steps;
    const x = Math.round((start.x + (end.x - start.x) * t) * 100) / 100;
    const y = Math.round((start.y + (end.y - start.y) * t) * 100) / 100;
    await cdp.send('Input.dispatchTouchEvent', {
      type: 'touchMove',
      touchPoints: [{ x, y, radiusX: 2, radiusY: 2, force: 1, id: 0 }],
    });
  }
  if (preReleaseMs > 0) await page.waitForTimeout(preReleaseMs);
  await cdp.send('Input.dispatchTouchEvent', {
    type: 'touchEnd',
    touchPoints: [],
  });

  const virtualDistancePx = Math.round(Math.hypot(toV.x - fromV.x, toV.y - fromV.y) * 10) / 10;
  recordAction('touch_launch_drag', {
    label,
    fromVirtual: fromV,
    toVirtual: toV,
    fromPage: { x: start.x, y: start.y },
    toPage: { x: end.x, y: end.y },
    virtualDistancePx,
    durationMs: steps * stepMs + preReleaseMs,
  });
}

async function takeStoryboardShot(page, filename, label) {
  const t0 = Date.now();
  const fullPath = path.join(outdir, filename);
  const buf = await page.screenshot({ path: fullPath });
  shotOverheadMs += Date.now() - t0;
  const shotMeta = { file: filename, atMs: relMs(), timestamp: nowIso(), label };
  screenshots.push(shotMeta);
  recordAction('screenshot', { file: filename, label });
  console.log(`[playtest] saved ${filename} (${label}) at +${shotMeta.atMs}ms`);
  return buf;
}

/**
 * Compute pixel difference metrics between two image buffers on a 72x128 grid using
 * an in-memory OffscreenCanvas inside Chromium (zero DOM side effects or extra packages).
 * `changedPixels` counts grid cells whose mean RGB delta exceeds 10 (out of 9,216 cells),
 * reliably separating small moving sprites on a static arena background from paused modals.
 */
async function compareImageBuffers(page, bufA, bufB, mime = 'image/png') {
  if (!bufA || !bufB) return { mae: 0, changedPixels: 0 };
  try {
    return await page.evaluate(async ([b64A, b64B, mimeType]) => {
      const decode = async (b64) => {
        const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
        const bmp = await createImageBitmap(new Blob([bytes], { type: mimeType }));
        const oc = new OffscreenCanvas(72, 128);
        const ctx = oc.getContext('2d');
        ctx.drawImage(bmp, 0, 0, 72, 128);
        bmp.close();
        return ctx.getImageData(0, 0, 72, 128).data;
      };
      const a = await decode(b64A);
      const b = await decode(b64B);
      let sum = 0;
      let changedPixels = 0;
      const pixels = 72 * 128;
      for (let i = 0; i < a.length; i += 4) {
        const delta = (Math.abs(a[i] - b[i]) + Math.abs(a[i + 1] - b[i + 1]) + Math.abs(a[i + 2] - b[i + 2])) / 3;
        sum += delta;
        if (delta > 10) changedPixels++;
      }
      return { mae: Math.round((sum / pixels) * 1000) / 1000, changedPixels };
    }, [bufA.toString('base64'), bufB.toString('base64'), mime]);
  } catch {
    return { mae: 0, changedPixels: 0 };
  }
}

async function measureLiveMotion(page, intervalMs = 350) {
  const opts = { type: 'jpeg', quality: 65, scale: 'css' };
  const f1 = await page.screenshot(opts);
  await page.waitForTimeout(intervalMs);
  const f2 = await page.screenshot(opts);
  return compareImageBuffers(page, f1, f2, 'image/jpeg');
}

let browser = null;
const gameplayObservations = {
  animatedDuringPlay: false,
  buildState: 'unknown',
  endDetectionReason: 'not_reached',
  draftProbesTriggered: 0,
  restartChangedScreen: false,
  maxPlayFrameDiffMae: 0,
  restartFrameDiffMae: 0,
};

try {
  browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_PATH || undefined,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  const page = await browser.newPage({
    viewport: VIEWPORT,
    deviceScaleFactor: DEVICE_SCALE_FACTOR,
    isMobile: true,
    hasTouch: true,
  });

  page.on('pageerror', (e) => {
    const msg = 'pageerror: ' + e.message;
    errors.push(msg);
    consoleLogs.push({ type: 'pageerror', text: e.message, atMs: relMs(), timestamp: nowIso() });
  });

  page.on('console', (m) => {
    const t = m.text();
    console.log(`[console.${m.type()}] ${t}`);
    consoleLogs.push({ type: m.type(), text: t, atMs: relMs(), timestamp: nowIso() });
    if (t.startsWith('BUILD ')) stamp = t.slice(6).trim();
    if (/\b(TOPPLED|BOWL CLEARED|RUN_END|GAME_OVER)\b/i.test(t)) consoleEndHint = t;
    if (m.type() === 'error' || /^(ERROR|SCRIPT ERROR):/.test(t)) errors.push(t);
  });

  recordAction('navigate', { url });
  await page.goto(url, { waitUntil: 'load' });

  const bootStart = Date.now();
  while (!stamp && Date.now() - bootStart < BOOT_TIMEOUT_MS && errors.length === 0) {
    await page.waitForTimeout(250);
  }
  loadMs = Date.now() - bootStart;

  if (!stamp) {
    errors.push('game never printed its BUILD stamp (did not start?)');
  } else {
    // Allow initial scene and WebGL frames to render cleanly before acting.
    await page.waitForTimeout(1500);

    const boxCheck = await page.locator('canvas').first().boundingBox().catch(() => null);
    if (!boxCheck) {
      errors.push('canvas element missing after BUILD stamp');
    } else {
      const cdp = await page.context().newCDPSession(page);
      const playPhaseStartMs = Date.now();

      // 1. Screenshot at start of run.
      const shot01 = await takeStoryboardShot(page, '01-start.png', 'Initial state after BUILD stamp');

      // 2. Pull-and-release launch (~150 virtual px away from player at (360, 600), release) + screenshot shortly after.
      // Dragging (-90, +120) = 150.0 virtual px launches the war-top up-right into Wave 1.
      await touchDrag(cdp, page, { x: 360, y: 600 }, { x: 270, y: 720 }, 'initial_launch_150px');
      await page.waitForTimeout(220);
      const shot02 = await takeStoryboardShot(page, '02-after-launch.png', 'Shortly after initial 150px slingshot launch');

      // 3. A few more launches toward/across the arena centre (360, 600), spaced > 0.75 s cooldown.
      const centreLaunches = [
        { from: { x: 360, y: 600 }, to: { x: 450, y: 480 }, label: 'centre_launch_1_down_left' }, // 150 px pull -> aims (-0.6, +0.8)
        { from: { x: 360, y: 600 }, to: { x: 216, y: 642 }, label: 'centre_launch_2_right_up' },  // 150 px pull -> aims (+0.96, -0.28)
        { from: { x: 360, y: 600 }, to: { x: 480, y: 690 }, label: 'centre_launch_3_up_left' },   // 150 px pull -> aims (-0.8, -0.6)
      ];
      for (const l of centreLaunches) {
        await page.waitForTimeout(850);
        await touchDrag(cdp, page, l.from, l.to, l.label);
      }

      // 4. Quick tap (Spark-Parry, <= 0.25 s hold, < 24 px move) + screenshot inside 0.28 s active ring window.
      await page.waitForTimeout(350);
      await touchTap(cdp, page, 360, 600, 'parry_tap');
      await page.waitForTimeout(85);
      const shot03 = await takeStoryboardShot(page, '03-after-parry.png', 'Shortly after quick parry tap');

      // 5. Continue periodic ~150 virtual px launches until ~10 s total of active play, then screenshot.
      const periodicPulls = [
        { from: { x: 360, y: 600 }, to: { x: 360, y: 750 }, label: 'periodic_launch_north' },
        { from: { x: 360, y: 600 }, to: { x: 510, y: 600 }, label: 'periodic_launch_west' },
        { from: { x: 360, y: 600 }, to: { x: 254, y: 494 }, label: 'periodic_launch_south_east' },
        { from: { x: 360, y: 600 }, to: { x: 466, y: 706 }, label: 'periodic_launch_north_west' },
        { from: { x: 360, y: 600 }, to: { x: 270, y: 720 }, label: 'periodic_launch_north_east' },
      ];
      let pullIdx = 0;
      const activePlayElapsed = () => Date.now() - playPhaseStartMs - shotOverheadMs;
      while (activePlayElapsed() < 10_000 && errors.length === 0) {
        const remaining = 10_000 - activePlayElapsed();
        if (remaining < 450) {
          await page.waitForTimeout(remaining);
          break;
        }
        await page.waitForTimeout(Math.min(900, remaining - 200));
        if (activePlayElapsed() >= 10_000) break;
        const p = periodicPulls[pullIdx % periodicPulls.length];
        await touchDrag(cdp, page, p.from, p.to, `${p.label}_${pullIdx + 1}`);
        pullIdx++;
      }
      await page.waitForTimeout(150);
      const shot04 = await takeStoryboardShot(page, '04-after-10s-play.png', 'After ~10s of active play with periodic launches');

      // Assess whether the build rendered animated gameplay across the 10 s active sequence.
      const d12 = await compareImageBuffers(page, shot01, shot02, 'image/png');
      const d23 = await compareImageBuffers(page, shot02, shot03, 'image/png');
      const d34 = await compareImageBuffers(page, shot03, shot04, 'image/png');
      const liveAt10s = await measureLiveMotion(page, 350);
      const maxMae = Math.max(d12.mae, d23.mae, d34.mae, liveAt10s.mae);
      const maxChanged = Math.max(d12.changedPixels, d23.changedPixels, d34.changedPixels, liveAt10s.changedPixels);
      gameplayObservations.maxPlayFrameDiffMae = maxMae;
      gameplayObservations.animatedDuringPlay = maxChanged > 3;
      gameplayObservations.buildState = gameplayObservations.animatedDuringPlay
        ? 'playable_or_animated'
        : 'static_placeholder';

      // 6. Idle / play until run ends (up to ~105 s after the 10 s active play phase), then screenshot end screen.
      if (!gameplayObservations.animatedDuringPlay) {
        // Placeholder screen has zero animation or input response; wait briefly to confirm stability.
        recordAction('wait_for_run_end', { mode: 'placeholder_short_wait', waitMs: 3000 });
        await page.waitForTimeout(3000);
        gameplayObservations.endDetectionReason = 'static_placeholder_detected';
      } else {
        const endWaitStartMs = Date.now();
        recordAction('wait_for_run_end', { mode: 'idle_until_end_or_timeout', maxWaitMs: MAX_END_WAIT_MS });
        let draft30Checked = false;
        let draft60Checked = false;

        while (Date.now() - endWaitStartMs < MAX_END_WAIT_MS && errors.length === 0) {
          if (consoleEndHint) {
            await page.waitForTimeout(500);
            gameplayObservations.endDetectionReason = 'console_end_hint';
            break;
          }

          const elapsedWaitMs = Date.now() - endWaitStartMs;
          const motion = await measureLiveMotion(page, 350);

          if (motion.changedPixels <= 3) {
            // Canvas stopped animating: either a 30s/60s Weapon Draft modal or the End Screen.
            // Probe (360, 605) — center of the middle Draft card, safely above SPIN AGAIN at (360, 920).
            await page.waitForTimeout(450);
            gameplayObservations.draftProbesTriggered++;
            await touchTap(cdp, page, 360, 605, 'modal_probe_middle_draft_card');
            await page.waitForTimeout(550);
            const postProbe = await measureLiveMotion(page, 350);
            if (postProbe.changedPixels <= 3) {
              gameplayObservations.endDetectionReason = 'end_screen_static';
              break;
            }
          } else {
            // In case a 30s or 60s Weapon Draft modal uses a pulsing animation, tap the middle card once past each mark.
            if (!draft30Checked && elapsedWaitMs >= 26_000) {
              draft30Checked = true;
              gameplayObservations.draftProbesTriggered++;
              await touchTap(cdp, page, 360, 605, 'scheduled_30s_draft_card_tap');
            } else if (!draft60Checked && elapsedWaitMs >= 58_000) {
              draft60Checked = true;
              gameplayObservations.draftProbesTriggered++;
              await touchTap(cdp, page, 360, 605, 'scheduled_60s_draft_card_tap');
            }
          }

          await page.waitForTimeout(2500);
        }

        if (gameplayObservations.endDetectionReason === 'not_reached') {
          gameplayObservations.endDetectionReason = 'max_wait_timeout';
        }
      }

      const shot05 = await takeStoryboardShot(page, '05-end-screen.png', 'End screen (or post-run state)');

      // 7. Tap SPIN AGAIN (420x96 button centered at (360, 920); wait > 0.35s open guard) and screenshot restart.
      await page.waitForTimeout(450);
      await touchTap(cdp, page, 360, 920, 'tap_spin_again');
      await page.waitForTimeout(600);
      const shot06 = await takeStoryboardShot(page, '06-after-restart.png', 'After tapping SPIN AGAIN');

      const restartDiff = await compareImageBuffers(page, shot05, shot06, 'image/png');
      gameplayObservations.restartFrameDiffMae = restartDiff.mae;
      gameplayObservations.restartChangedScreen = restartDiff.changedPixels > 3;
    }
  }
} catch (err) {
  const msg = `playtest exception: ${err?.message || String(err)}`;
  errors.push(msg);
  console.error(msg);
} finally {
  if (browser) {
    await browser.close().catch(() => {});
  }
}

const finishedMs = Date.now();
const pass = Boolean(stamp) && errors.length === 0;
const report = {
  pass,
  status: pass ? 'PASS' : 'FAIL',
  url,
  buildStamp: stamp,
  startedAt,
  finishedAt: new Date(finishedMs).toISOString(),
  durationMs: finishedMs - runStartedMs,
  loadMs,
  viewport: {
    ...VIEWPORT,
    deviceScaleFactor: DEVICE_SCALE_FACTOR,
    designWidth: DESIGN_W,
    designHeight: DESIGN_H,
    canvasResizePolicy: 2,
  },
  canvasMapping: canvasMappingSample,
  gameplayObservations,
  screenshots,
  actions,
  consoleErrors: errors,
  consoleLogs,
};

const reportPath = path.join(outdir, 'playtest.json');
await fs.writeFile(reportPath, JSON.stringify(report, null, 2) + '\n', 'utf8');

console.log(
  `stamp=${stamp} buildState=${gameplayObservations.buildState} shots=${screenshots.length} errors=${errors.length} total_ms=${report.durationMs}`
);
if (!pass) {
  console.error('PLAYTEST FAILED:\n' + errors.join('\n'));
  process.exit(1);
}
console.log('PLAYTEST OK');
