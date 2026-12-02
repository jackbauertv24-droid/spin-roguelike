// Automated mobile playtest: load the exported web build in headless Chromium (portrait phone viewport),
// actively play a touch-only run (aimed slingshot launches, reactive parry taps, weapon draft picks)
// until the real End Screen ("TOPPLED!" or "GAUNTLET CLEARED!") appears, tap SPIN AGAIN to verify restart,
// save an ordered screenshot storyboard and <outdir>/playtest.json, and fail only on boot/page/Godot errors.
// Usage: node tools/playtest.mjs [--tutorial] <url> <outdir>
import fs from 'node:fs/promises';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';

const { chromium } = createRequire(import.meta.url)('playwright');

const DESIGN_W = 720;
const DESIGN_H = 1280;
const VIEWPORT = { width: 390, height: 693 };
const DEVICE_SCALE_FACTOR = 2;
// Start combat gestures below draft cards and the restart button.
const COMBAT_TOUCH = { x: 360, y: 1090 };
const BOOT_TIMEOUT_MS = Number(process.env.PLAYTEST_BOOT_TIMEOUT_MS || 60_000);
const MAX_END_WAIT_MS = Number(process.env.PLAYTEST_MAX_WAIT_MS || 150_000);

// 6x9 normalized glyph templates for Godot's built-in font on the 22px HUD countdown timer (0..9).
const DIGIT_TEMPLATES = {
  '0': [
    '011110110011100011100001100001100001100011110011011110',
    '011110110011110011110001110001110001110011110011011110',
  ],
  '1': [
    '000111011111110011000011000011000011000011000011000011',
    '000111011111100011000011000011000011000011000011000011',
    '001111111111100011000011000011000011000011000011000011',
  ],
  '2': ['011110100011000011000011000110001100011000110000111111'],
  '3': [
    '111110000011000011000110011110000011000011000011111110',
    '111110100011000011000110011110000011000011000011111110',
  ],
  '4': ['000110000110001110011010010010100010111111000010000010'],
  '5': [
    '111111110000110000111100111111000011000011000011111110',
    '111111110000110000111110000111000001000001000011111110',
  ],
  '6': ['001111011000110000111110110011110001110001110011011110'],
  '7': ['111111000011000010000010000110001100001100001000011000'],
  '8': ['011110110011110011011110011110110011110001110011011110'],
  '9': ['011110110011100011100011111111001011000011000010111100'],
};

const args = process.argv.slice(2);
const tutorialMode = args.includes('--tutorial');
const [buildUrl, outdir, ...extraArgs] = args.filter(arg => arg !== '--tutorial');
if (!buildUrl || !outdir || extraArgs.length) {
  console.error('Usage: node tools/playtest.mjs [--tutorial] <url> <outdir>');
  process.exit(1);
}

const targetUrl = new URL(buildUrl);
targetUrl.searchParams.set('qa_tutorial', tutorialMode ? '1' : '0');
const url = targetUrl.href;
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
let canvasMappingSample = null;
let shotIndex = 0;

function recordAction(type, detail = {}) {
  const entry = { type, atMs: relMs(), timestamp: nowIso(), ...detail };
  actions.push(entry);
  return entry;
}

/**
 * Decode an 8-bit RGB/RGBA PNG buffer directly in Node via zlib (zero browser main-thread contention).
 */
function decodePng(buf) {
  let pos = 8;
  let width = 0;
  let height = 0;
  let colorType = 6;
  const idats = [];
  while (pos + 8 <= buf.length) {
    const len = buf.readUInt32BE(pos);
    const type = buf.toString('ascii', pos + 4, pos + 8);
    const data = buf.subarray(pos + 8, pos + 8 + len);
    if (type === 'IHDR') {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      colorType = data[9];
    } else if (type === 'IDAT') {
      idats.push(data);
    } else if (type === 'IEND') {
      break;
    }
    pos += 12 + len;
  }
  const bpp = colorType === 6 ? 4 : 3;
  const stride = width * bpp;
  const raw = zlib.inflateSync(Buffer.concat(idats));
  const pixels = new Uint8Array(width * height * bpp);
  for (let y = 0; y < height; y++) {
    const f = raw[y * (stride + 1)];
    const srcOff = y * (stride + 1) + 1;
    const dstOff = y * stride;
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? pixels[dstOff + x - bpp] : 0;
      const b = y > 0 ? pixels[dstOff - stride + x] : 0;
      const c = x >= bpp && y > 0 ? pixels[dstOff - stride + x - bpp] : 0;
      let v = raw[srcOff + x];
      if (f === 1) v = (v + a) & 255;
      else if (f === 2) v = (v + b) & 255;
      else if (f === 3) v = (v + ((a + b) >> 1)) & 255;
      else if (f === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a);
        const pb = Math.abs(p - b);
        const pc = Math.abs(p - c);
        const pr = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
        v = (v + pr) & 255;
      }
      pixels[dstOff + x] = v;
    }
  }
  return { width, height, bpp, pixels };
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
  if (canvasMappingSample?.box && !canvasMappingSample.box.fallback) {
    return canvasMappingSample.box;
  }
  const box = await page.locator('canvas').first().boundingBox().catch(() => null);
  if (!box || box.width <= 0 || box.height <= 0) {
    return { x: 0, y: 0, width: VIEWPORT.width, height: VIEWPORT.height, fallback: true };
  }
  return box;
}

async function touchTap(cdp, page, vx, vy, label, holdMs = 48) {
  const box = await getCanvasBox(page);
  const pt = mapDesignToPage(vx, vy, box);
  canvasMappingSample ??= { box, scale: pt.scale, offsetX: pt.offsetX, offsetY: pt.offsetY };

  const press = cdp.send('Input.dispatchTouchEvent', {
    type: 'touchStart',
    touchPoints: [{ x: pt.x, y: pt.y, radiusX: 2, radiusY: 2, force: 1, id: 0 }],
  });
  const release = () => cdp.send('Input.dispatchTouchEvent', {
    type: 'touchEnd',
    touchPoints: [],
  });
  if (holdMs === 0) {
    // Queue both events before waiting on the renderer so a slow frame cannot
    // turn a tutorial tap into a hold.
    await Promise.all([press, release()]);
  } else {
    await press;
    await page.waitForTimeout(holdMs);
    await release();
  }

  recordAction('touch_tap', {
    label,
    virtual: { x: vx, y: vy },
    page: { x: pt.x, y: pt.y },
    holdMs,
  });
}

async function touchDrag(cdp, page, fromV, toV, label, { steps = 5, stepMs = 12, preReleaseMs = 14, onHeld } = {}) {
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
  if (onHeld) await onHeld();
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

function matchDigit(bits, width, allowedDigits) {
  let bestDigit = null;
  let bestDist = Infinity;
  for (const d of allowedDigits) {
    if (d === '1' && width > 9) continue;
    if (d !== '1' && width < 6) continue;
    for (const tpl of DIGIT_TEMPLATES[d]) {
      let dist = 0;
      for (let i = 0; i < 54; i++) {
        if (bits[i] !== tpl[i]) dist++;
      }
      if (dist < bestDist) {
        bestDist = dist;
        bestDigit = d;
      }
    }
  }
  return bestDist <= 10 ? bestDigit : null;
}

function decodeHudTimer(glyphs) {
  if (!Array.isArray(glyphs) || glyphs.length < 4) return null;
  const [mG, colonG, s1G, s2G] = glyphs.slice(-4);
  if (colonG.w > 6 || colonG.h > 14 || mG.h < 10 || s1G.h < 10 || s2G.h < 10) return null;
  const m = matchDigit(mG.bits, mG.w, ['0', '1']);
  const s1 = matchDigit(s1G.bits, s1G.w, ['0', '1', '2', '3', '4', '5']);
  const s2 = matchDigit(s2G.bits, s2G.w, ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']);
  if (!m || !s1 || !s2) return null;
  const text = `${m}:${s1}${s2}`;
  if (m === '1' && Number(`${s1}${s2}`) > 30) return null;
  return text;
}

/**
 * Inspect a PNG frame directly in Node mapped onto 720x1280 virtual design coordinates.
 * Classifies UI screen state from explicit HUD/modal visual invariants (NOT static-frame heuristics):
 * - 'end_cleared': dimmed bowl rim + SPIN AGAIN button fill/border/text + gold "GAUNTLET CLEARED!" title
 * - 'end_toppled': dimmed bowl rim + SPIN AGAIN button fill/border/text + red "TOPPLED!" title
 * - 'draft': dimmed bowl rim + 3 weapon draft cards + white "BOLT A RIM WEAPON" title (no SPIN AGAIN)
 * - 'play': bright golden bowl rim (active play, including hit-stop and topple squash)
 */
function inspectPngBuffer(pngBuf) {
  const { width, height, bpp, pixels } = decodePng(pngBuf);
  const px = (vx, vy) => {
    const sx = Math.min(width - 1, Math.max(0, Math.round((vx / DESIGN_W) * width)));
    const sy = Math.min(height - 1, Math.max(0, Math.round((vy / DESIGN_H) * height)));
    const i = (sy * width + sx) * bpp;
    return [pixels[i], pixels[i + 1], pixels[i + 2]];
  };
  const luma = ([r, g, b]) => 0.299 * r + 0.587 * g + 0.114 * b;
  const maxCh = (vx, vy) => {
    const [r, g, b] = px(vx, vy);
    return Math.max(r, g, b);
  };

  // 1. Bowl rim brightness (~142 in PLAY/HIT_STOP; ~40 under 0.72 modal overlay).
  const rimPts = [[360, 260], [360, 940], [22, 600], [698, 600]];
  const rimLuma = rimPts.reduce((s, [x, y]) => s + luma(px(x, y)), 0) / rimPts.length;

  // 2. SPIN AGAIN button signature at Rect2(150, 872, 420, 96).
  let restartBorder = 0;
  let restartFill = 0;
  let restartText = 0;
  for (let x = 200; x <= 520; x += 8) {
    for (const y of [872, 873, 874, 966, 967, 968]) {
      const [r, g, b] = px(x, y);
      if ((r > 175 && g > 145 && r - b > 35) || (r > 55 && r < 85 && g > 55 && g < 88 && b > 65 && b < 100)) {
        restartBorder++;
      }
    }
    const [ri, gi, bi] = px(x, 892);
    if (ri >= 22 && ri <= 55 && gi >= 20 && gi <= 52 && bi >= 32 && bi <= 68) restartFill++;
  }
  for (let y = 904; y <= 936; y += 3) {
    for (let x = 260; x <= 460; x += 4) {
      const [r, g, b] = px(x, y);
      if (r > 115 && g > 115 && b > 115 && Math.abs(r - b) < 25) restartText++;
    }
  }

  // 3. Draft cards signature across 3 columns [48..216], [276..444], [504..672] spanning y=430..750 (M1 & M2),
  //    plus M2 card header badges (★ FUSE -> TIER II or ⚡ SYNERGY at y=442..469) and REFORGE button (y=800..868).
  const cardOriginsX = [28, 256, 484];
  const cardBadges = [false, false, false];
  let matchedDraftCols = 0;
  for (let cIdx = 0; cIdx < 3; cIdx++) {
    const x0 = cardOriginsX[cIdx] + 20;
    const x1 = cardOriginsX[cIdx] + 188;
    let colFill = 0;
    let colTotal = 0;
    for (const y of [475, 535, 595, 675]) {
      for (let x = x0 + 16; x <= x1 - 16; x += 16) {
        colTotal++;
        const [ri, gi, bi] = px(x, y);
        const isSlate = ri >= 22 && ri <= 55 && gi >= 20 && gi <= 52 && bi >= 32 && bi <= 68 && bi - gi >= 4;
        if (isSlate) colFill++;
      }
    }
    if (colFill >= Math.floor(colTotal * 0.65)) matchedDraftCols++;

    let badgeGold = 0;
    for (let y = 442; y <= 469; y += 3) {
      for (let x = x0; x <= x1; x += 6) {
        const [r, g, b] = px(x, y);
        if (r > 185 && g > 150 && b < 165 && r - b > 40) badgeGold++;
      }
    }
    cardBadges[cIdx] = badgeGold >= 8;
  }

  let reforgeGoldBorder = 0;
  for (let x = 215; x <= 505; x += 12) {
    for (const y of [800, 801, 867, 868]) {
      const [r, g, b] = px(x, y);
      if (r > 175 && g > 145 && r - b > 35) reforgeGoldBorder++;
    }
  }
  let rpmDangerRed = 0;
  for (let y = 1050; y <= 1095; y += 5) {
    for (let x = 315; x <= 405; x += 6) {
      const [r, g, b] = px(x, y);
      if (r > 45 && r - g > 16 && r - b > 16) rpmDangerRed++;
    }
  }

  // 4. Modal title regions:
  //    End title (y = 280..420): GOLD ("GAUNTLET CLEARED!") or RED ("TOPPLED!").
  //    Draft title: WHITE ("BOLT A RIM WEAPON") at y = 338..418 (M1) or y = 42..96 (M2).
  let titleGold = 0;
  let titleRed = 0;
  let titleWhite = 0;
  for (let y = 280; y <= 420; y += 3) {
    for (let x = 110; x <= 610; x += 4) {
      const [r, g, b] = px(x, y);
      if (r > 195 && g > 170 && b < 165 && r - b > 50) titleGold++;
      else if (r > 195 && g < 135 && b < 135 && r - g > 75) titleRed++;
      else if (y >= 338 && r > 200 && g > 200 && b > 200) titleWhite++;
    }
  }
  for (let y = 44; y <= 94; y += 3) {
    for (let x = 130; x <= 590; x += 5) {
      const [r, g, b] = px(x, y);
      if (r > 200 && g > 200 && b > 200) titleWhite++;
    }
  }

  let stageLabelPixels = 0;
  for (let y = 31; y <= 63; y += 3) {
    for (let x = 28; x <= 180; x += 4) {
      const [r, g, b] = px(x, y);
      if (r > 200 && g > 200 && b > 200) stageLabelPixels++;
    }
  }

  // 5. HUD Timer glyph extraction at the “BOSS IN” row when resolution is >= 360px wide.
  const glyphs = [];
  if (width >= 360) {
    let peak = 0;
    for (let y = 34; y <= 60; y++) {
      for (let x = 275; x <= 449; x++) peak = Math.max(peak, maxCh(x, y));
    }
    if (peak >= 38) {
      const thr = Math.max(30, peak * 0.52);
      let segStart = -1;
      const segs = [];
      for (let x = 275; x <= 449; x++) {
        let on = false;
        for (let y = 34; y <= 60; y++) {
          if (maxCh(x, y) >= thr) {
            on = true;
            break;
          }
        }
        if (on && segStart === -1) segStart = x;
        else if (!on && segStart !== -1) {
          segs.push([segStart, x - 1]);
          segStart = -1;
        }
      }
      if (segStart !== -1) segs.push([segStart, 449]);

      for (const [x0, x1] of segs) {
        let y0 = 60;
        let y1 = 34;
        for (let y = 34; y <= 60; y++) {
          for (let x = x0; x <= x1; x++) {
            if (maxCh(x, y) >= thr) {
              if (y < y0) y0 = y;
              if (y > y1) y1 = y;
            }
          }
        }
        let bits = '';
        for (let gy = 0; gy < 9; gy++) {
          for (let gx = 0; gx < 6; gx++) {
            const sx = Math.round(x0 + ((gx + 0.5) * (x1 - x0)) / 6);
            const sy = Math.round(y0 + ((gy + 0.5) * (y1 - y0)) / 9);
            bits += maxCh(sx, sy) >= thr ? '1' : '0';
          }
        }
        glyphs.push({ w: x1 - x0 + 1, h: y1 - y0 + 1, bits });
      }
    }
  }

  // 6. Arena tracking (player brass core + Clay Demon-Pots vs Crimson Saw-Tops inside r < 270).
  const redPts = [];
  const goldPts = [];
  const cyanPts = [];
  const ivoryPts = [];
  for (let y = 330; y <= 870; y += 7) {
    for (let x = 90; x <= 630; x += 7) {
      const dx = x - 360;
      const dy = y - 600;
      if (dx * dx + dy * dy > 268 * 268) continue;
      const [r, g, b] = px(x, y);
      if (r < 105 && g > 155 && b > 155) cyanPts.push([x, y]);
      if (r > 205 && g > 155 && b < 140 && r - b > 70) {
        goldPts.push([x, y]);
      } else if (r > 155 && g < 98 && b < 98 && r - g > 65) {
        redPts.push([x, y]);
      } else if (r > 190 && g > 175 && b > 155 && Math.abs(r - b) < 45) {
        ivoryPts.push([x, y]);
      }
    }
  }

  // The M3 boss HP bar keeps its gold border as health drops.
  const bossBar = [236, 300, 360, 420, 484].filter((x) => [51, 52, 53, 54, 66, 67, 68, 69].some((y) => {
    const [r, g, b] = px(x, y);
    return r > 185 && g > 145 && b < 165;
  })).length >= 4;

  // Pinpoint the Regent's cyan hub inside its red body, separate from the player's gold hub.
  let bossPos = null;
  let bestHub = 1;
  if (bossBar) {
    for (const [x, y] of cyanPts) {
      const hub = cyanPts.filter(([cx, cy]) => Math.hypot(cx - x, cy - y) <= 11);
      if (hub.length <= bestHub) continue;
      const redBody = redPts.filter(([rx, ry]) => Math.hypot(rx - x, ry - y) <= 42).length;
      if (redBody < 9) continue;
      bossPos = {
        x: hub.reduce((sum, point) => sum + point[0], 0) / hub.length,
        y: hub.reduce((sum, point) => sum + point[1], 0) / hub.length,
      };
      bestHub = hub.length;
    }
  }

  // Pick a compact gold cluster instead of averaging the player with fixed pillars.
  const playerGold = goldPts.filter(([x, y]) => !bossPos || Math.hypot(x - bossPos.x, y - bossPos.y) > 56);
  let playerPos = { x: 360, y: 600, fallback: true };
  let bestCore = 1;
  for (const [x, y] of playerGold) {
    const core = playerGold.filter(([gx, gy]) => Math.hypot(gx - x, gy - y) <= 24);
    if (core.length <= bestCore) continue;
    playerPos = {
      x: core.reduce((sum, point) => sum + point[0], 0) / core.length,
      y: core.reduce((sum, point) => sum + point[1], 0) / core.length,
    };
    bestCore = core.length;
  }

  const buckets = new Map();
  for (const [rx, ry] of redPts) {
    if (Math.hypot(rx - playerPos.x, ry - playerPos.y) < 44) continue;
    const key = `${Math.floor(rx / 64)}_${Math.floor(ry / 64)}`;
    const cur = buckets.get(key) || { sx: 0, sy: 0, n: 0, ivory: 0 };
    cur.sx += rx;
    cur.sy += ry;
    cur.n++;
    buckets.set(key, cur);
  }
  for (const [ix, iy] of ivoryPts) {
    const key = `${Math.floor(ix / 64)}_${Math.floor(iy / 64)}`;
    const cur = buckets.get(key);
    if (cur) cur.ivory++;
  }
  const enemies = [];
  for (const b of buckets.values()) {
    if (b.n >= 2) {
      const ex = Math.round(b.sx / b.n);
      const ey = Math.round(b.sy / b.n);
      const isPot = b.ivory >= 1 || b.n <= 5;
      enemies.push({
        x: ex,
        y: ey,
        kind: isPot ? 'pot' : 'saw',
        weight: b.n,
        dist: Math.round(Math.hypot(ex - playerPos.x, ey - playerPos.y)),
      });
    }
  }
  enemies.sort((a, b) => {
    if (a.kind !== b.kind) return a.kind === 'pot' ? -1 : 1;
    return a.dist - b.dist;
  });

  const modalDimmed = rimLuma < 85;
  const hasRestartButton = restartFill >= 28 && restartText >= 12 && restartBorder >= 4;
  const hasDraftCards = matchedDraftCols >= 2 && !hasRestartButton;

  let screen = 'unknown';
  if (modalDimmed && hasRestartButton && (titleGold >= 35 || titleRed >= 35)) {
    screen = titleGold >= titleRed ? 'end_cleared' : 'end_toppled';
  } else if (modalDimmed && hasDraftCards && titleWhite >= 36) {
    screen = 'draft';
  } else if (bossBar || stageLabelPixels >= 24 || rimLuma >= 95) {
    screen = 'play';
  } else {
    screen = 'placeholder_or_transition';
  }

  return {
    screen,
    isEndScreen: screen === 'end_cleared' || screen === 'end_toppled',
    isDraftModal: screen === 'draft',
    timerText: screen === 'play' && !bossBar ? decodeHudTimer(glyphs) : null,
    bossBar: screen === 'play' && bossBar,
    bossPos,
    launchReady: px(316, 1224)[1] > 170,
    parryReady: px(614, 1224)[1] > 170,
    playerPos,
    enemies: enemies.slice(0, 6),
    cardBadges,
    canReforgeSafely: reforgeGoldBorder >= 6,
    rpmDangerRed,
    lifeGainFlash: px(250, 1139).every((channel) => channel >= 235),
    tutorialGainFlash: tutorialMode && [1138, 1139, 1140, 1141].some(y =>
      [180, 220, 260, 300, 340, 380, 420, 460, 500, 540].every(x =>
        px(x, y).every(channel => channel >= 185))),
    tutorialGoldHeadline: tutorialMode && hasGoldText(px, 82, 638, 107, 135),
    tutorialLaunchRefund: tutorialMode && hasGoldText(px, 100, 320, 1180, 1205),
  };
}

function hasGoldText(px, left, right, top, bottom) {
  let goldPixels = 0;
  for (let y = top; y <= bottom; y += 2) {
    for (let x = left; x <= right; x += 3) {
      const [r, g, b] = px(x, y);
      if (r > 215 && g > 175 && b < 170 && ++goldPixels > 25) return true;
    }
  }
  return false;
}

function comparePngBuffers(bufA, bufB) {
  if (!bufA || !bufB) return { mae: 0, changedPixels: 0 };
  try {
    const a = decodePng(bufA);
    const b = decodePng(bufB);
    let sum = 0;
    let changedPixels = 0;
    const cols = 72;
    const rows = 128;
    for (let gy = 0; gy < rows; gy++) {
      for (let gx = 0; gx < cols; gx++) {
        const ax = Math.floor(((gx + 0.5) * a.width) / cols);
        const ay = Math.floor(((gy + 0.5) * a.height) / rows);
        const bx = Math.floor(((gx + 0.5) * b.width) / cols);
        const by = Math.floor(((gy + 0.5) * b.height) / rows);
        const ai = (ay * a.width + ax) * a.bpp;
        const bi = (by * b.width + bx) * b.bpp;
        const delta =
          (Math.abs(a.pixels[ai] - b.pixels[bi]) +
            Math.abs(a.pixels[ai + 1] - b.pixels[bi + 1]) +
            Math.abs(a.pixels[ai + 2] - b.pixels[bi + 2])) /
          3;
        sum += delta;
        if (delta > 10) changedPixels++;
      }
    }
    return { mae: Math.round((sum / (cols * rows)) * 1000) / 1000, changedPixels };
  } catch {
    return { mae: 0, changedPixels: 0 };
  }
}

async function captureCdpPng(cdp, scale = 1) {
  const res = await cdp.send('Page.captureScreenshot', {
    format: 'png',
    optimizeForSpeed: true,
    clip: { x: 0, y: 0, width: VIEWPORT.width, height: VIEWPORT.height, scale },
  });
  return Buffer.from(res.data, 'base64');
}

let latestLiveFrame = null;
const tutorialFrames = [];
async function startLiveFrames(cdp, everyNthFrame = 2) {
  cdp.on('Page.screencastFrame', event => {
    const { data, sessionId } = event;
    latestLiveFrame = { data, receivedAt: Date.now() };
    if (tutorialMode) {
      tutorialFrames.push(event);
      if (tutorialFrames.length > 24) tutorialFrames.shift();
    }
    void cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
  });
  await cdp.send('Page.startScreencast', {
    format: 'png',
    maxWidth: VIEWPORT.width * DEVICE_SCALE_FACTOR,
    maxHeight: VIEWPORT.height * DEVICE_SCALE_FACTOR,
    everyNthFrame,
  });
}

async function getLivePng(cdp) {
  return latestLiveFrame && Date.now() - latestLiveFrame.receivedAt < 250
    ? Buffer.from(latestLiveFrame.data, 'base64')
    : await captureCdpPng(cdp);
}

async function inspectLiveScreen(cdp) {
  return inspectPngBuffer(await getLivePng(cdp));
}

async function takeStoryboardShot(cdp, slug, label, frame = null) {
  shotIndex++;
  const filename = `${String(shotIndex).padStart(2, '0')}-${slug}.png`;
  const fullPath = path.join(outdir, filename);
  // Reuse the exact frame that triggered the observation when available.
  const buf = frame ?? await captureCdpPng(cdp, DEVICE_SCALE_FACTOR);
  await fs.writeFile(fullPath, buf);
  const info = inspectPngBuffer(buf);

  const shotMeta = {
    file: filename,
    atMs: relMs(),
    timestamp: nowIso(),
    label,
    detectedScreen: info.screen,
    timerText: info.timerText,
    isEndScreen: info.isEndScreen,
  };
  screenshots.push(shotMeta);
  recordAction('screenshot', {
    file: filename,
    label,
    detectedScreen: info.screen,
    timerText: info.timerText,
    isEndScreen: info.isEndScreen,
  });
  console.log(
    `[playtest] saved ${filename} (screen=${info.screen} timer=${info.timerText ?? 'n/a'}) at +${shotMeta.atMs}ms`
  );
  return { buf, info, filename };
}

function distPointToSegment(px, py, ax, ay, bx, by) {
  const vx = bx - ax;
  const vy = by - ay;
  const lenSq = vx * vx + vy * vy;
  if (lenSq < 1) return Math.hypot(px - ax, py - ay);
  const t = Math.max(0, Math.min(1, ((px - ax) * vx + (py - ay) * vy) / lenSq));
  return Math.hypot(px - (ax + t * vx), py - (ay + t * vy));
}

function buildAimedPull(state, fallbackAngleRad, pullPx = 178) {
  let dx = Math.cos(fallbackAngleRad);
  let dy = Math.sin(fallbackAngleRad);
  if (state?.bossPos) {
    const angle = Math.atan2(state.bossPos.y - state.playerPos.y, state.bossPos.x - state.playerPos.x);
    dx = Math.cos(angle);
    dy = Math.sin(angle);
  } else if (state?.enemies?.length > 0 && state?.playerPos) {
    const px = state.playerPos.x;
    const py = state.playerPos.y;
    const saws = state.enemies.filter((e) => e.kind === 'saw');
    const pots = state.enemies.filter((e) => e.kind === 'pot');

    // Pick nearest Clay Pot whose launch lane stays clear (>= 92px) of any 800-RPM-damage Saw-Top.
    let chosen = null;
    for (const pot of pots) {
      const vx = pot.x - px;
      const vy = pot.y - py;
      const len = Math.hypot(vx, vy);
      if (len <= 12) continue;
      const ex = px + (vx / len) * Math.min(260, len + 70);
      const ey = py + (vy / len) * Math.min(260, len + 70);
      const blockedBySaw = saws.some((s) => distPointToSegment(s.x, s.y, px, py, ex, ey) < 92);
      if (!blockedBySaw) {
        chosen = pot;
        break;
      }
    }

    if (chosen) {
      const len = Math.hypot(chosen.x - px, chosen.y - py);
      dx = (chosen.x - px) / len;
      dy = (chosen.y - py) / len;
    } else if (saws.length > 0) {
      // Kite tangentially away from the nearest Saw-Top toward the open side of bowl center (360, 600).
      const saw = saws[0];
      const sx = px - saw.x;
      const sy = py - saw.y;
      const slen = Math.max(1, Math.hypot(sx, sy));
      const ux = sx / slen;
      const uy = sy / slen;
      // Blend away-from-saw with center-seeking so we don't corner ourselves on the rim.
      const cx = (360 - px) / 260;
      const cy = (600 - py) / 260;
      const kx = ux * 0.75 + cx * 0.65 - uy * 0.35;
      const ky = uy * 0.75 + cy * 0.65 + ux * 0.35;
      const klen = Math.max(1e-3, Math.hypot(kx, ky));
      dx = kx / klen;
      dy = ky / klen;
    } else {
      const any = state.enemies[0];
      const len = Math.hypot(any.x - px, any.y - py);
      if (len > 12) {
        dx = (any.x - px) / len;
        dy = (any.y - py) / len;
      }
    }
  } else if (state?.playerPos && !state.playerPos.fallback) {
    const cx = 360 - state.playerPos.x;
    const cy = 600 - state.playerPos.y;
    const clen = Math.hypot(cx, cy);
    if (clen > 40) {
      dx = cx / clen;
      dy = cy / clen;
    }
  }
  const from = COMBAT_TOUCH;
  const to = {
    x: Math.round(from.x - dx * pullPx),
    y: Math.round(from.y - dy * pullPx),
  };
  return { from, to, dx, dy };
}

function buildReboundPull(prevPull, offsetRad = 0.38, pullPx = 178) {
  const baseAngle = Math.atan2(-prevPull.dy, -prevPull.dx) + offsetRad;
  return {
    from: { x: 360, y: 600 },
    to: {
      x: Math.round(360 - Math.cos(baseAngle) * pullPx),
      y: Math.round(600 - Math.sin(baseAngle) * pullPx),
    },
    dx: Math.cos(baseAngle),
    dy: Math.sin(baseAngle),
  };
}


const TUTORIAL_TOUCH = { x: 360, y: 900 };

async function tutorialState(page) {
  return await page.evaluate(() => window.deadspinTutorialObserver.state);
}

async function waitForTutorial(page, predicate, argument) {
  const handle = await page.waitForFunction(predicate, argument, { timeout: 20000 });
  await handle.dispose();
  return await tutorialState(page);
}

async function tutorialPull(cdp, page, state, target, slug, onHeld) {
  const [px, py] = state.player;
  const [, x, y] = target;
  const distance = Math.hypot(x - px, y - py) || 1;
  const to = {
    x: Math.round(TUTORIAL_TOUCH.x - (178 * (x - px)) / distance),
    y: Math.round(TUTORIAL_TOUCH.y - (178 * (y - py)) / distance),
  };
  await touchDrag(cdp, page, TUTORIAL_TOUCH, to, slug,
    { steps: 3, stepMs: 8, preReleaseMs: onHeld ? 55 : 8, onHeld });
}

function nearestTutorialTarget(state) {
  const distance = ([, x, y]) => Math.hypot(x - state.player[0], y - state.player[1]);
  return state.targets.reduce((nearest, target) =>
    distance(target) < distance(nearest) ? target : nearest);
}

async function launchUntil(cdp, page, step, kills, label) {
  for (let attempt = 0; attempt < 12; attempt++) {
    const state = await waitForTutorial(
      page,
      ({ targetStep, targetKills }) => {
        const s = window.deadspinTutorialObserver.state;
        return Boolean(s && (s.step !== targetStep || s.kills >= targetKills || s.launchReady));
      },
      { targetStep: step, targetKills: kills }
    );
    if (state.step !== step || state.kills >= kills) return state;
    if (!state.targets?.length) {
      await page.waitForTimeout(40);
      continue;
    }
    await tutorialPull(cdp, page, state, nearestTutorialTarget(state), label);
    const hitDeadline = Date.now() + 380;
    while (Date.now() < hitDeadline) {
      const cur = await tutorialState(page);
      if (!cur || cur.step !== step || cur.kills >= kills) return cur;
      await page.waitForTimeout(25);
    }
  }
  throw new Error('tutorial launch did not hit: ' + label);
}

async function waitForScreencastFrame(cdp, observedAt, matches, lesson) {
  const matchingFrame = ({ data, metadata }) => {
    // A qualifying frame may arrive just before the observer result crosses CDP.
    if (metadata.timestamp * 1000 < observedAt - 400) return null;
    const frame = Buffer.from(data, 'base64');
    return matches(inspectPngBuffer(frame)) ? frame : null;
  };
  for (const event of tutorialFrames) {
    const frame = matchingFrame(event);
    if (frame) return frame;
  }
  return new Promise((resolve, reject) => {
    const onFrame = event => {
      let frame;
      try {
        frame = matchingFrame(event);
        if (!frame) return;
      } catch (error) {
        clearTimeout(timer);
        cdp.off('Page.screencastFrame', onFrame);
        reject(error);
        return;
      }
      clearTimeout(timer);
      cdp.off('Page.screencastFrame', onFrame);
      resolve(frame);
    };
    const timer = setTimeout(() => {
      cdp.off('Page.screencastFrame', onFrame);
      reject(new Error('Screencast did not show ' + lesson));
    }, 5000);
    cdp.on('Page.screencastFrame', onFrame);
  });
}

async function landTutorialParry(cdp, page, step, slug) {
  const landed = state => step === 3 ? state.parries >= 1 : state.bossParried;
  for (let attempt = 0; attempt < 8; attempt++) {
    const cue = await waitForTutorial(page, targetStep => {
      const current = window.deadspinTutorialObserver.state;
      return current && (current.step !== targetStep || current.cue);
    }, step);
    if (cue.step === step && !landed(cue)) {
      await touchTap(cdp, page, TUTORIAL_TOUCH.x, TUTORIAL_TOUCH.y, 'tutorial_' + slug, 0);
    }
    const state = await waitForTutorial(page, targetStep => {
      const current = window.deadspinTutorialObserver.state;
      return current && (current.step !== targetStep || !current.cue);
    }, step);
    if (landed(state)) {
      return step === 3
        ? waitForScreencastFrame(cdp, state.observedAt, frame => frame.tutorialGainFlash, 'parry impact')
        : null;
    }
    if (state.step !== step) break;
  }
  throw new Error('Tutorial parry could not be landed: ' + slug);
}

async function parryTutorialCue(cdp, page, step, slug) {
  const cue = await waitForTutorial(page, () => window.deadspinTutorialObserver.state?.cue);
  // Read the cue from the stream while sending the tap, so PNG capture cannot
  // outlast the parry window.
  return Promise.all([
    waitForScreencastFrame(cdp, cue.observedAt, frame => frame.tutorialGoldHeadline, slug),
    landTutorialParry(cdp, page, step, slug),
  ]);
}

async function captureTutorial(cdp, page) {
  let state = await waitForTutorial(page, () => window.deadspinTutorialObserver.state !== null);
  if (state.step !== 1) throw new Error('QA tutorial did not open at Smash');

  await tutorialPull(cdp, page, state, state.targets[0], 'tutorial_aim_smash', async () =>
    takeStoryboardShot(cdp, 'smash', 'Step 1 held pull-aim into the north Pot', await captureCdpPng(cdp)));
  await startLiveFrames(cdp, 1);
  await launchUntil(cdp, page, 1, 1, 'tutorial_step1_smash');
  await waitForTutorial(page, () => window.deadspinTutorialObserver.state?.step === 2);
  state = await launchUntil(cdp, page, 2, 2, 'tutorial_first_chain_pot');
  if (state.step !== 2 || state.kills !== 2 || state.targets.length !== 1) {
    throw new Error('tutorial Chain Pot refill frame was missed');
  }
  await takeStoryboardShot(cdp, 'chain-launch-refill', 'Step 2 first Chain Pot kill and launch refill',
    await waitForScreencastFrame(cdp, state.observedAt, frame => frame.launchReady && frame.tutorialLaunchRefund, 'launch refill'));
  await launchUntil(cdp, page, 2, 3, 'tutorial_second_chain_pot');

  const [sawCueFrame, impactFrame] = await parryTutorialCue(cdp, page, 3, 'parry-tap-now');
  await takeStoryboardShot(cdp, 'parry-tap-now', 'Step 3 slow-motion Saw-Top parry cue', sawCueFrame);
  await takeStoryboardShot(cdp, 'parry-success', 'Step 3 successful Spark-Parry and RPM gain', impactFrame);

  state = await waitForTutorial(page, () => window.deadspinTutorialObserver.state?.step === 4);
  await takeStoryboardShot(cdp, 'build', 'Step 4 blueprint, weapon choices, Fusion and Synergy',
    await waitForScreencastFrame(cdp, state.observedAt, frame => frame.isDraftModal, 'training draft'));
  await touchTap(cdp, page, 360, 585, 'tutorial_pick_cleaver', 0);
  state = await waitForTutorial(page, () => {
    const s = window.deadspinTutorialObserver.state;
    return s?.step === 5 && s.summoned && s.targets.some(([kind, , , , spawning]) => kind === 2 && !spawning);
  });
  if (state.kills === 3) {
    const skulls = state.targets.filter(([kind, , , , spawning]) => kind === 2 && !spawning);
    await tutorialPull(cdp, page, state, nearestTutorialTarget({ ...state, targets: skulls }), 'tutorial_launch_at_skull');
  }
  state = await waitForTutorial(page, () => {
    const s = window.deadspinTutorialObserver.state;
    return s?.step === 5 && s.kills > 3;
  });
  const [skullFrame, [bossCueFrame]] = await Promise.all([
    waitForScreencastFrame(cdp, state.observedAt,
      frame => frame.bossBar && !frame.tutorialGoldHeadline && frame.tutorialGainFlash, 'Skull-Top refill'),
    parryTutorialCue(cdp, page, 5, 'boss-parry'),
  ]);
  await takeStoryboardShot(cdp, 'skulls-fuel', 'Step 5 Skull-Top kill and +240 RPM refill', skullFrame);
  await takeStoryboardShot(cdp, 'boss-parry', 'Step 5 slow-motion Sovereign Charge cue', bossCueFrame);

  const finishDeadline = Date.now() + 30000;
  while (Date.now() < finishDeadline) {
    state = await tutorialState(page);
    if (!state || state.ready || state.step === 0) break;
    if (state.step !== 5) throw new Error('tutorial finale advanced before capture');
    const regent = state.targets.find(([kind]) => kind === 3);
    if (state.launchReady && regent) {
      await tutorialPull(cdp, page, state, regent, 'tutorial_finish_regent');
    } else if (regent) {
      const dist = Math.hypot(regent[1] - state.player[0], regent[2] - state.player[1]);
      if (dist <= 165) await touchTap(cdp, page, TUTORIAL_TOUCH.x, TUTORIAL_TOUCH.y, 'tutorial_regent_followup_parry', 0);
    }
    await page.waitForTimeout(45);
  }
  if (!state?.ready) throw new Error('tutorial Regent was not defeated');
  await takeStoryboardShot(cdp, 'ready', 'Tutorial completion before the real run',
    await waitForScreencastFrame(cdp, state.observedAt, frame => frame.tutorialGoldHeadline && !frame.bossBar, 'tutorial finale'));
  await waitForTutorial(page, () => window.deadspinTutorialObserver.state?.step === 0);
}

async function handleDraftIfOpen(cdp, page, frame, liveState, draftsState) {
  if (!liveState.isDraftModal) return false;

  const draftNum = draftsState.count + 1;
  let current = (await takeStoryboardShot(cdp, `draft-${draftNum}`, `Weapon Draft ${draftNum} modal`, frame)).info;

  // On Draft 1, exercise custom Blueprint Ring socket placement:
  // Tap opposite Socket 3 (264, 258) to preview Balanced Gyro / non-adjacent badges, screenshot,
  // then tap adjacent Socket 5 (408, 175) (5<->0 wrap) so adjacent Alloy Synergies with Socket 0 activate!
  let oppBadges = null;
  if (draftNum === 1) {
    await touchTap(cdp, page, 264, 258, 'draft_1_select_socket_3_opposite');
    await page.waitForTimeout(160);
    const oppShot = await takeStoryboardShot(cdp, 'draft-1-socket-3', 'Draft 1 retargeted to opposite Socket 3');
    oppBadges = oppShot.info.cardBadges;

    await touchTap(cdp, page, 408, 175, 'draft_1_select_socket_5_wrap_adjacent');
    await page.waitForTimeout(160);
    current = await inspectLiveScreen(cdp);
  }

  // If no card currently shows a Fusion/Synergy gold header badge and REFORGE (-300 RPM) is safe & enabled,
  // tap REFORGE at (360, 834) once to roll 3 fresh cards and hunt for Fusion / Alloy Synergy!
  if (!current.cardBadges.some(Boolean) && current.canReforgeSafely && current.rpmDangerRed < 3) {
    await touchTap(cdp, page, 360, 834, `draft_${draftNum}_reforge`);
    await page.waitForTimeout(200);
    const refShot = await takeStoryboardShot(cdp, `draft-${draftNum}-reforged`, `Draft ${draftNum} after REFORGE (-300 RPM)`);
    current = refShot.info;
    draftsState.reforgesUsed++;
    oppBadges = null;
  }

  const cardChoices = [
    { x: 132, y: 585, name: 'card_0_left' },
    { x: 360, y: 585, name: 'card_1_center' },
    { x: 588, y: 585, name: 'card_2_right' },
  ];

  // Prefer a card displaying a gold Fusion or Alloy Synergy badge.
  const badgedIdx = current.cardBadges.findIndex(Boolean);
  const chosenIdx = badgedIdx >= 0 ? badgedIdx : draftsState.count % cardChoices.length;
  const pick = cardChoices[chosenIdx];
  let badgeKind = 'none';
  if (badgedIdx >= 0) {
    if (oppBadges) {
      badgeKind = oppBadges[badgedIdx] ? 'fusion' : 'synergy';
    } else {
      badgeKind = 'fusion_or_synergy';
    }
    draftsState.badgedPicks++;
    if (badgeKind === 'fusion') draftsState.fusionsTriggered++;
    if (badgeKind === 'synergy') draftsState.synergiesTriggered++;
  }

  await touchTap(cdp, page, pick.x, pick.y, `draft_${draftNum}_pick_${pick.name}_${badgeKind}`);
  await page.waitForTimeout(240);

  let after = await inspectLiveScreen(cdp);
  if (after.isDraftModal) {
    await touchTap(cdp, page, 360, 585, `draft_${draftNum}_retry_center_card`);
    await page.waitForTimeout(240);
    after = await inspectLiveScreen(cdp);
  }

  if (after.screen === 'play') {
    draftsState.count++;
    recordAction('draft_completed', {
      draftNumber: draftsState.count,
      picked: pick.name,
      badgeKind,
      nextScreen: after.screen,
    });
    // Capture arena immediately after forging a Fusion or Synergy so rim collar / synergy arc is visible!
    if (badgedIdx >= 0 && after.screen === 'play') {
      await page.waitForTimeout(180);
      await takeStoryboardShot(cdp, `post-draft-${draftsState.count}-build`, `Arena rim after Draft ${draftsState.count} (${badgeKind})`);
    }
    return true;
  }
  return false;
}

let browser = null;
let endReason = 'not_reached';
let finalTimerText = null;
let lastObservedTimerText = null;
const draftsState = {
  count: 0,
  reforgesUsed: 0,
  badgedPicks: 0,
  fusionsTriggered: 0,
  synergiesTriggered: 0,
};
let endScreenshotFile = null;
let finalScreenshotIsEndScreen = false;
let restartScreenshotFile = null;
let restartVerified = false;
let buildState = 'unknown';
let animatedDuringPlay = false;
let maxPlayFrameDiffMae = 0;
let restartFrameDiffMae = 0;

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
    if (m.type() === 'error' || /^(ERROR|SCRIPT ERROR):/.test(t)) errors.push(t);
  });

  if (tutorialMode) {
    await page.addInitScript(() => {
      window.deadspinTutorialObserver = {
        state: null,
        update(json) { this.state = { ...JSON.parse(json), observedAt: Date.now() }; },
      };
    });
  }
  recordAction('navigate', { url });
  await page.goto(url, { waitUntil: 'load' });

  const bootStart = Date.now();
  while (!stamp && Date.now() - bootStart < BOOT_TIMEOUT_MS && errors.length === 0) {
    await page.waitForTimeout(150);
  }
  loadMs = Date.now() - bootStart;

  if (!stamp) {
    errors.push('game never printed its BUILD stamp (did not start?)');
  } else {
    // Brief settle so Wave 1 renders, without starving initial 3,500 RPM before the opening launch.
    await page.waitForTimeout(100);

    const boxCheck = await page.locator('canvas').first().boundingBox().catch(() => null);
    if (!boxCheck) {
      errors.push('canvas element missing after BUILD stamp');
    } else if (tutorialMode) {
      const cdp = await page.context().newCDPSession(page);
      await captureTutorial(cdp, page);
      endReason = 'tutorial_completed';
    } else {
      const cdp = await page.context().newCDPSession(page);

      // 1. Screenshot at start of run (fast CDP capture keeps RPM near 3,500 for 1-shot Pot shatters).
      const shotStart = await takeStoryboardShot(cdp, 'start', 'Initial state after BUILD stamp');
      if (shotStart.info.timerText) lastObservedTimerText = shotStart.info.timerText;

      // Keep the original real-run slugs while capturing the held shot and its impact.
      const initialPull = {
        from: { x: 360, y: 714 }, to: { x: 360, y: 894 },
      };
      let shotAim;
      await touchDrag(cdp, page, initialPull.from, initialPull.to, 'initial_launch', {
        steps: 3, stepMs: 8, preReleaseMs: 55,
        onHeld: async () => {
          shotAim = await takeStoryboardShot(cdp, 'after-launch', 'Held opening aim before release');
        },
      });

      await startLiveFrames(cdp);
      // Select a rendered frame during the refill flash, even when the browser runs slowly.
      let impactFrame;
      let latestFrame;
      const impactDeadline = Date.now() + 1200;
      do {
        await page.waitForTimeout(30);
        latestFrame = await getLivePng(cdp);
        if (inspectPngBuffer(latestFrame).lifeGainFlash) impactFrame = latestFrame;
        else if (impactFrame) break;
      } while (Date.now() < impactDeadline);
      if (!impactFrame) recordAction('opening_refill_flash_not_detected');
      const shotImpact = await takeStoryboardShot(cdp, 'after-parry', 'Opening pot shatter and RPM refill',
        impactFrame ?? latestFrame);

      await touchTap(cdp, page, COMBAT_TOUCH.x, COMBAT_TOUCH.y, 'parry_tap', 32);
      await page.waitForTimeout(90);
      await takeStoryboardShot(cdp, 'parry-attempt', 'After the opening parry tap', await getLivePng(cdp));
      const d12 = comparePngBuffers(shotStart.buf, shotAim.buf);
      const d23 = comparePngBuffers(shotAim.buf, shotImpact.buf);
      maxPlayFrameDiffMae = Math.max(d12.mae, d23.mae);
      animatedDuringPlay = Math.max(d12.changedPixels, d23.changedPixels) > 3 || shotStart.info.screen === 'play';
      buildState = animatedDuringPlay ? 'playable_or_animated' : 'static_placeholder';

      let cycle = 0;
      let bossActive = false;
      let bossNumber = 0;
      let bossParryShots = 0;
      let capturedCountdown = false;
      if (!animatedDuringPlay) {
        endReason = 'static_placeholder';
      } else {
        const postPlayStartMs = Date.now();
        recordAction('active_play_until_end', { maxWaitMs: MAX_END_WAIT_MS });

        while (Date.now() - postPlayStartMs < MAX_END_WAIT_MS && errors.length === 0) {
          const frame = await getLivePng(cdp);
          const live = inspectPngBuffer(frame);
          if (live.timerText) lastObservedTimerText = live.timerText;

          if (live.isEndScreen) {
            await page.waitForTimeout(400);
            const confirmed = await inspectLiveScreen(cdp);
            if (confirmed.timerText) lastObservedTimerText = confirmed.timerText;
            if (confirmed.isEndScreen) {
              endReason = confirmed.screen === 'end_cleared' ? 'bowl_cleared' : 'toppled';
              break;
            }
          }

          if (await handleDraftIfOpen(cdp, page, frame, live, draftsState)) {
            bossActive = false;
            continue;
          }

          if (live.screen !== 'play') {
            await page.waitForTimeout(65);
            continue;
          }

          if (live.timerText === '0:01' && !capturedCountdown) {
            await takeStoryboardShot(cdp, 'before-boss-' + (bossNumber + 1), 'Horde countdown at one second', frame);
            capturedCountdown = true;
          }
          if (live.bossBar && !bossActive) {
            bossNumber++;
            bossParryShots = 0;
            capturedCountdown = false;
            bossActive = true;
            await takeStoryboardShot(cdp, 'boss-' + bossNumber + '-arrival', 'Boss HUD first detected', frame);
          }
          const bossDistance = live.bossPos
            ? Math.hypot(live.bossPos.x - live.playerPos.x, live.bossPos.y - live.playerPos.y)
            : Infinity;
          const threatening = live.enemies.some((e) => e.dist <= (e.kind === 'saw' ? 145 : 118));
          if (live.parryReady && (bossDistance <= 155 || threatening || (live.bossBar && !live.bossPos))) {
            await touchTap(cdp, page, COMBAT_TOUCH.x, COMBAT_TOUCH.y, live.bossBar ? 'boss_parry' : 'reactive_parry', 32);
            if (live.bossBar && bossParryShots < 4) {
              bossParryShots++;
              await page.waitForTimeout(90);
              await takeStoryboardShot(cdp, 'boss-' + bossNumber + '-parry-' + bossParryShots, 'After a boss parry attempt', await getLivePng(cdp));
            }
          }
          if (live.launchReady) {
            const pull = buildAimedPull(live, cycle * 2.39996);
            await touchDrag(cdp, page, pull.from, pull.to, live.bossBar ? 'boss_launch' : 'horde_launch',
              { steps: 3, stepMs: 8, preReleaseMs: 8 });
          }
          cycle++;
          await page.waitForTimeout(65);
        }

        if (endReason === 'not_reached') {
          endReason = 'timeout';
        }
      }

      // Ensure > 0.35s END_GUARD has elapsed so SPIN AGAIN renders enabled before capturing end screen.
      await page.waitForTimeout(380);
      const shotEnd = await takeStoryboardShot(cdp, 'end-screen', 'End screen');
      endScreenshotFile = shotEnd.filename;
      finalScreenshotIsEndScreen = shotEnd.info.isEndScreen;
      finalTimerText = shotEnd.info.timerText;
      if (shotEnd.info.screen === 'end_cleared') endReason = 'bowl_cleared';
      else if (shotEnd.info.screen === 'end_toppled') endReason = 'toppled';

      if (finalScreenshotIsEndScreen) {
        await page.waitForTimeout(150);
        await touchTap(cdp, page, 360, 920, 'tap_spin_again', 55);
        await page.waitForTimeout(450);
        const shotRestart = await takeStoryboardShot(cdp, 'after-restart', 'After tapping SPIN AGAIN');
        restartScreenshotFile = shotRestart.filename;

        const restartDiff = comparePngBuffers(shotEnd.buf, shotRestart.buf);
        restartFrameDiffMae = restartDiff.mae;
        restartVerified = shotRestart.info.screen === 'play' && restartDiff.changedPixels > 20;
      }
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
const gameplayObservations = {
  animatedDuringPlay,
  buildState,
  endReason,
  finalTimerText,
  lastObservedTimerText,
  draftsHandled: draftsState.count,
  reforgesUsed: draftsState.reforgesUsed,
  badgedDraftPicks: draftsState.badgedPicks,
  fusionsTriggered: draftsState.fusionsTriggered,
  synergiesTriggered: draftsState.synergiesTriggered,
  endScreenshotFile,
  finalScreenshotIsEndScreen,
  restartScreenshotFile,
  restartVerified,
  maxPlayFrameDiffMae,
  restartFrameDiffMae,
};

const report = {
  mode: tutorialMode ? 'tutorial' : 'normal',
  pass,
  status: pass ? 'PASS' : 'FAIL',
  url,
  buildStamp: stamp,
  startedAt,
  finishedAt: new Date(finishedMs).toISOString(),
  durationMs: finishedMs - runStartedMs,
  loadMs,
  endReason,
  finalTimerText,
  draftsHandled: draftsState.count,
  reforgesUsed: draftsState.reforgesUsed,
  badgedDraftPicks: draftsState.badgedPicks,
  fusionsTriggered: draftsState.fusionsTriggered,
  synergiesTriggered: draftsState.synergiesTriggered,
  finalScreenshotIsEndScreen,
  restartVerified,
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

const reportPath = path.join(outdir, tutorialMode ? 'tutorial.json' : 'playtest.json');
await fs.writeFile(reportPath, JSON.stringify(report, null, 2) + '\n', 'utf8');

console.log(
  `stamp=${stamp} endReason=${endReason} finalTimer=${finalTimerText ?? 'null'} drafts=${draftsState.count} endScreen=${finalScreenshotIsEndScreen} restart=${restartVerified} shots=${screenshots.length} errors=${errors.length} total_ms=${report.durationMs}`
);
if (!pass) {
  console.error('PLAYTEST FAILED:\n' + errors.join('\n'));
  process.exit(1);
}
console.log('PLAYTEST OK');
