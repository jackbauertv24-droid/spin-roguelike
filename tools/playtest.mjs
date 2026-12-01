// Automated mobile playtest: load the exported web build in headless Chromium (portrait phone viewport),
// actively play a touch-only run (aimed slingshot launches, reactive parry taps, weapon draft picks)
// until the real End Screen ("TOPPLED!" or "BOWL CLEARED!") appears, tap SPIN AGAIN to verify restart,
// save an ordered screenshot storyboard and <outdir>/playtest.json, and fail only on boot/page/Godot errors.
// Usage: node tools/playtest.mjs <url> <outdir>
import fs from 'node:fs/promises';
import path from 'node:path';
import zlib from 'node:zlib';
import { chromium } from 'playwright';

const DESIGN_W = 720;
const DESIGN_H = 1280;
const VIEWPORT = { width: 390, height: 693 };
const DEVICE_SCALE_FACTOR = 2;
const BOOT_TIMEOUT_MS = Number(process.env.PLAYTEST_BOOT_TIMEOUT_MS || 60_000);
const MAX_END_WAIT_MS = Number(process.env.PLAYTEST_MAX_WAIT_MS || 150_000);

// 6x9 normalized glyph templates for Godot's built-in font on the 44px HUD countdown timer (0..9).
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
let canvasMappingSample = null;
let shotOverheadMs = 0;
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

async function touchDrag(cdp, page, fromV, toV, label, { steps = 5, stepMs = 12, preReleaseMs = 14 } = {}) {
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

function matchDigit(bits, width, allowedDigits) {
  let bestDigit = null;
  let bestDist = Infinity;
  for (const d of allowedDigits) {
    if (d === '1' && width > 17) continue;
    if (d !== '1' && width < 12) continue;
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
  if (!Array.isArray(glyphs) || glyphs.length !== 4) return null;
  const [mG, colonG, s1G, s2G] = glyphs;
  if (colonG.w > 12 || colonG.h > 26 || mG.h < 20 || s1G.h < 20 || s2G.h < 20) return null;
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
 * - 'end_cleared': dimmed bowl rim + SPIN AGAIN button fill/border/text + gold "BOWL CLEARED!" title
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

  // 3. Draft cards signature across 3 columns [48..216], [276..444], [504..672] spanning y=460..735 (covers M1 & M2 layouts).
  let matchedDraftCols = 0;
  let draftCardText = 0;
  for (const [x0, x1] of [[48, 216], [276, 444], [504, 672]]) {
    let colFill = 0;
    let colTotal = 0;
    for (const y of [475, 535, 595, 675]) {
      for (let x = x0 + 16; x <= x1 - 16; x += 16) {
        colTotal++;
        const [ri, gi, bi] = px(x, y);
        // Card interior (#23212f) or weapon icon/label pixels inside the card
        const isSlate = ri >= 22 && ri <= 55 && gi >= 20 && gi <= 52 && bi >= 32 && bi <= 68 && bi - gi >= 4;
        if (isSlate) colFill++;
      }
    }
    if (colFill >= Math.floor(colTotal * 0.65)) matchedDraftCols++;
    for (let y = 590; y <= 680; y += 6) {
      for (let x = x0 + 16; x <= x1 - 16; x += 10) {
        const [r, g, b] = px(x, y);
        if (r > 195 && g > 195 && b > 195) draftCardText++;
      }
    }
  }

  // 4. Modal title regions:
  //    End title (y = 280..420): GOLD ("BOWL CLEARED!") or RED ("TOPPLED!").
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

  // 5. HUD Timer glyph extraction at Rect2(295..425, 34..72) when resolution is >= 360px wide.
  const glyphs = [];
  if (width >= 360) {
    let peak = 0;
    for (let y = 34; y <= 72; y++) {
      for (let x = 295; x <= 425; x++) peak = Math.max(peak, maxCh(x, y));
    }
    if (peak >= 38) {
      const thr = Math.max(30, peak * 0.52);
      let segStart = -1;
      const segs = [];
      for (let x = 295; x <= 425; x++) {
        let on = false;
        for (let y = 34; y <= 72; y++) {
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
      if (segStart !== -1) segs.push([segStart, 425]);

      for (const [x0, x1] of segs) {
        let y0 = 72;
        let y1 = 34;
        for (let y = 34; y <= 72; y++) {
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
  let brassX = 0;
  let brassY = 0;
  let brassN = 0;
  const redPts = [];
  const ivoryPts = [];
  for (let y = 330; y <= 870; y += 7) {
    for (let x = 90; x <= 630; x += 7) {
      const dx = x - 360;
      const dy = y - 600;
      if (dx * dx + dy * dy > 268 * 268) continue;
      const [r, g, b] = px(x, y);
      if (r > 205 && g > 155 && b < 140 && r - b > 70) {
        brassX += x;
        brassY += y;
        brassN++;
      } else if (r > 155 && g < 98 && b < 98 && r - g > 65) {
        redPts.push([x, y]);
      } else if (r > 190 && g > 175 && b > 155 && Math.abs(r - b) < 45) {
        ivoryPts.push([x, y]);
      }
    }
  }

  const playerPos = brassN >= 2
    ? { x: Math.round(brassX / brassN), y: Math.round(brassY / brassN) }
    : { x: 360, y: 600, fallback: true };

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

  const timerText = decodeHudTimer(glyphs);
  const modalDimmed = rimLuma < 85;
  const hasRestartButton = restartFill >= 28 && restartText >= 12 && restartBorder >= 4;
  const hasDraftCards = matchedDraftCols === 3 && !hasRestartButton;

  let screen = 'unknown';
  if (modalDimmed && hasRestartButton && (titleGold >= 35 || titleRed >= 35)) {
    screen = titleGold >= titleRed ? 'end_cleared' : 'end_toppled';
  } else if (modalDimmed && hasDraftCards && titleWhite >= 40) {
    screen = 'draft';
  } else if (rimLuma >= 95) {
    screen = 'play';
  } else {
    screen = 'placeholder_or_transition';
  }

  return {
    screen,
    isEndScreen: screen === 'end_cleared' || screen === 'end_toppled',
    isDraftModal: screen === 'draft',
    timerText,
    playerPos,
    enemies: enemies.slice(0, 5),
  };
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
    clip: { x: 0, y: 0, width: VIEWPORT.width, height: VIEWPORT.height, scale },
  });
  return Buffer.from(res.data, 'base64');
}

async function inspectLiveScreen(cdp) {
  const buf = await captureCdpPng(cdp, 1);
  return inspectPngBuffer(buf);
}

async function takeStoryboardShot(cdp, slug, label) {
  shotIndex++;
  const filename = `${String(shotIndex).padStart(2, '0')}-${slug}.png`;
  const t0 = Date.now();
  const fullPath = path.join(outdir, filename);
  // Capture full 2x retina PNG directly via CDP (avoids Playwright's multi-second animation stability wait).
  const buf = await captureCdpPng(cdp, DEVICE_SCALE_FACTOR);
  await fs.writeFile(fullPath, buf);
  const info = inspectPngBuffer(buf);
  shotOverheadMs += Date.now() - t0;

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

function buildAimedPull(state, fallbackAngleRad, pullPx = 178) {
  let dx = Math.cos(fallbackAngleRad);
  let dy = Math.sin(fallbackAngleRad);
  if (state?.enemies?.length > 0 && state?.playerPos) {
    const target = state.enemies[0];
    const vx = target.x - state.playerPos.x;
    const vy = target.y - state.playerPos.y;
    const len = Math.hypot(vx, vy);
    if (len > 12) {
      dx = vx / len;
      dy = vy / len;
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
  const from = { x: 360, y: 600 };
  const to = {
    x: Math.round(360 - dx * pullPx),
    y: Math.round(600 - dy * pullPx),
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

async function handleDraftIfOpen(cdp, page, liveState, draftsState) {
  if (!liveState.isDraftModal) return false;

  await page.waitForTimeout(160);
  const draftNum = draftsState.count + 1;
  await takeStoryboardShot(cdp, `draft-${draftNum}`, `Weapon Draft ${draftNum} modal`);

  // Pick from left/center/right draft cards at y=585 (centered inside both M1 y=460..750 and M2 y=430..742 cards).
  const cardChoices = [
    { x: 132, y: 585, name: 'card_0_left' },
    { x: 360, y: 585, name: 'card_1_center' },
    { x: 588, y: 585, name: 'card_2_right' },
  ];
  const pick = cardChoices[draftsState.count % cardChoices.length];
  await touchTap(cdp, page, pick.x, pick.y, `draft_${draftNum}_pick_${pick.name}`);
  await page.waitForTimeout(240);

  let after = await inspectLiveScreen(cdp);
  if (after.isDraftModal) {
    await touchTap(cdp, page, 360, 585, `draft_${draftNum}_retry_center_card`);
    await page.waitForTimeout(240);
    after = await inspectLiveScreen(cdp);
  }

  if (!after.isDraftModal) {
    draftsState.count++;
    recordAction('draft_completed', { draftNumber: draftsState.count, picked: pick.name, nextScreen: after.screen });
    return true;
  }
  return false;
}

let browser = null;
let endReason = 'not_reached';
let finalTimerText = null;
let lastObservedTimerText = null;
const draftsState = { count: 0 };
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
    await page.waitForTimeout(300);

    const boxCheck = await page.locator('canvas').first().boundingBox().catch(() => null);
    if (!boxCheck) {
      errors.push('canvas element missing after BUILD stamp');
    } else {
      const cdp = await page.context().newCDPSession(page);
      const playPhaseStartMs = Date.now();

      // 1. Screenshot at start of run (fast CDP capture keeps RPM near 3,500 for 1-shot Pot shatters).
      const shotStart = await takeStoryboardShot(cdp, 'start', 'Initial state after BUILD stamp');
      if (shotStart.info.timerText) lastObservedTimerText = shotStart.info.timerText;

      // 2. Pull-and-release launch (~178 virtual px full-power pull into initial Clay Pot) + screenshot shortly after.
      const initialPull = buildAimedPull(shotStart.info, -Math.PI / 2, 178);
      await touchDrag(cdp, page, initialPull.from, initialPull.to, 'initial_launch');
      await page.waitForTimeout(180);
      const shotLaunch = await takeStoryboardShot(cdp, 'after-launch', 'Shortly after initial slingshot launch');
      if (shotLaunch.info.timerText) lastObservedTimerText = shotLaunch.info.timerText;

      // 3. Three aimed launches across the arena, spaced > 0.75s cooldown so none are blocked.
      for (let i = 0; i < 3 && errors.length === 0; i++) {
        const live = await inspectLiveScreen(cdp);
        if (live.timerText) lastObservedTimerText = live.timerText;
        if (live.isEndScreen) break;
        if (await handleDraftIfOpen(cdp, page, live, draftsState)) continue;
        const pull = buildAimedPull(live, (i + 1) * 2.1, 178);
        await touchDrag(cdp, page, pull.from, pull.to, `early_arena_launch_${i + 1}`);
        await page.waitForTimeout(220);
      }

      // 4. Quick tap (Spark-Parry) + screenshot inside 0.28s active parry ring window.
      await page.waitForTimeout(160);
      await touchTap(cdp, page, 360, 600, 'parry_tap', 48);
      await page.waitForTimeout(55);
      const shotParry = await takeStoryboardShot(cdp, 'after-parry', 'Shortly after quick parry tap');
      if (shotParry.info.timerText) lastObservedTimerText = shotParry.info.timerText;

      // 5. Continue freshly-aimed launches until ~10 s of gameplay have elapsed, then screenshot.
      let cycle = 0;
      const activePlayElapsed = () => Date.now() - playPhaseStartMs - shotOverheadMs;
      while (activePlayElapsed() < 10_000 && errors.length === 0) {
        if (10_000 - activePlayElapsed() < 300) {
          await page.waitForTimeout(Math.max(0, 10_000 - activePlayElapsed()));
          break;
        }
        const tSnap = Date.now();
        const live = cycle === 0 ? shotParry.info : await inspectLiveScreen(cdp);
        if (cycle > 0) shotOverheadMs += Date.now() - tSnap;
        if (live.timerText) lastObservedTimerText = live.timerText;
        if (live.isEndScreen) break;
        if (await handleDraftIfOpen(cdp, page, live, draftsState)) continue;

        const p1 = buildAimedPull(live, cycle * 2.39996, 178);
        await touchDrag(cdp, page, p1.from, p1.to, `play10s_aimed_launch_${cycle + 1}`);
        cycle++;
        await page.waitForTimeout(260);
      }
      await page.waitForTimeout(120);
      const shot10s = await takeStoryboardShot(cdp, 'after-10s-play', 'After ~10s of active play');
      if (shot10s.info.timerText) lastObservedTimerText = shot10s.info.timerText;

      // Check whether the canvas rendered animated gameplay vs a static placeholder screen.
      const d12 = comparePngBuffers(shotStart.buf, shotLaunch.buf);
      const d23 = comparePngBuffers(shotLaunch.buf, shotParry.buf);
      const d34 = comparePngBuffers(shotParry.buf, shot10s.buf);
      maxPlayFrameDiffMae = Math.max(d12.mae, d23.mae, d34.mae);
      const maxChanged = Math.max(d12.changedPixels, d23.changedPixels, d34.changedPixels);
      animatedDuringPlay = maxChanged > 3 || shotStart.info.screen === 'play' || shot10s.info.isEndScreen;
      buildState = animatedDuringPlay ? 'playable_or_animated' : 'static_placeholder';

      if (shot10s.info.isDraftModal) {
        await handleDraftIfOpen(cdp, page, shot10s.info, draftsState);
      }

      // 6. Keep playing actively (freshly-aimed Pot launches + reactive parry taps + weapon drafts)
      //    until the real End Screen ("TOPPLED!" or "BOWL CLEARED!") is visually confirmed.
      if (!animatedDuringPlay) {
        recordAction('wait_for_run_end', { mode: 'placeholder_short_wait', waitMs: 2500 });
        await page.waitForTimeout(2500);
        endReason = 'static_placeholder';
      } else if (shot10s.info.isEndScreen) {
        endReason = shot10s.info.screen === 'end_cleared' ? 'bowl_cleared' : 'toppled';
      } else {
        const postPlayStartMs = Date.now();
        recordAction('active_play_until_end', { maxWaitMs: MAX_END_WAIT_MS });

        while (Date.now() - postPlayStartMs < MAX_END_WAIT_MS && errors.length === 0) {
          const live = await inspectLiveScreen(cdp);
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

          if (await handleDraftIfOpen(cdp, page, live, draftsState)) {
            continue;
          }

          // Reactive parry when a Saw-Top or Clay Pot is within immediate clash distance.
          const threatening = live.enemies.find((e) => e.dist <= (e.kind === 'saw' ? 120 : 85));
          if (threatening && cycle % 3 === 0) {
            await touchTap(cdp, page, 360, 600, `reactive_parry_tap_${cycle + 1}`, 48);
            await page.waitForTimeout(90);
          }

          const p1 = buildAimedPull(live, cycle * 2.39996, 178);
          await touchDrag(cdp, page, p1.from, p1.to, `active_aimed_launch_${cycle + 1}`);
          cycle++;
          await page.waitForTimeout(220);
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
      finalTimerText = shotEnd.info.timerText ?? lastObservedTimerText;
      if (shotEnd.info.screen === 'end_cleared') endReason = 'bowl_cleared';
      else if (shotEnd.info.screen === 'end_toppled') endReason = 'toppled';

      // 7. Tap SPIN AGAIN at (360, 920) and screenshot restart.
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
  draftsHandled: draftsState.count,
  endScreenshotFile,
  finalScreenshotIsEndScreen,
  restartScreenshotFile,
  restartVerified,
  maxPlayFrameDiffMae,
  restartFrameDiffMae,
};

const report = {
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

const reportPath = path.join(outdir, 'playtest.json');
await fs.writeFile(reportPath, JSON.stringify(report, null, 2) + '\n', 'utf8');

console.log(
  `stamp=${stamp} endReason=${endReason} finalTimer=${finalTimerText ?? 'null'} drafts=${draftsState.count} endScreen=${finalScreenshotIsEndScreen} restart=${restartVerified} shots=${screenshots.length} errors=${errors.length} total_ms=${report.durationMs}`
);
if (!pass) {
  console.error('PLAYTEST FAILED:\n' + errors.join('\n'));
  process.exit(1);
}
console.log('PLAYTEST OK');
