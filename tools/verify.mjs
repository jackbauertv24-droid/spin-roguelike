// Gate runner: machine-checks a task's work in its worktree. Zero LLM tokens.
// Usage: node tools/verify.mjs <task.json> <worktree> [--base <ref>] [--run-dir <dir>]
// Prints a compact digest and writes <worktree>/scratch/verify.json. Exit 0 = all gates pass.
import fs from 'fs'; import path from 'path'; import zlib from 'zlib'; import { execSync, spawnSync } from 'child_process';

const args = process.argv.slice(2);
const spec = JSON.parse(fs.readFileSync(args[0], 'utf8'));
const wt = path.resolve(args[1]);
const opt = k => { const i = args.indexOf(k); return i > -1 ? args[i + 1] : null; };
const base = opt('--base') || spec.base || 'main';
const runDir = opt('--run-dir');
const sh = (c, cwd = wt) => execSync(c, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const results = [];
const gate = (name, fn) => { try { const r = fn(); results.push({ gate: name, pass: r.pass, detail: r.detail || '' }); }
  catch (e) { results.push({ gate: name, pass: false, detail: String(e.message || e).split('\n').slice(0, 6).join(' | ') }); } };
const glob = g => new RegExp('^' + g.split('**').map(p => p.split('*').map(s => s.replace(/[.+?^${}()|[\]\\]/g, '\\$&')).join('[^/]*')).join('.*') + '$');

// Changed files vs base (committed on the branch + uncommitted), ignoring Godot .uid/.import noise and scratch/.
const changed = [...new Set([
  ...sh(`git diff --name-only ${base}...HEAD`).split('\n'),
  ...sh('git status --porcelain --untracked-files=all').split('\n').map(l => l.slice(3)),
].filter(f => f && !/\.(uid|import)$/.test(f) && !f.startsWith('scratch/')))]
  // Files identical to the base (e.g. brought in by merging main into the task branch) are not the task's changes.
  .filter(f => { try { execSync(`git diff --quiet ${base} -- '${f}'`, { cwd: wt, stdio: 'ignore' }); return false; } catch { return true; } });

// 1. Agent run finished cleanly (exit 0, no output-length stop).
if (runDir) gate('agent-finished', () => {
  const meta = fs.readFileSync(path.join(runDir, 'run.meta'), 'utf8');
  const exits = [...meta.matchAll(/exit\d* (\d+)/g)].map(m => +m[1]); const last = exits.pop();
  let length = false; for (const f of ['run.jsonl']) { const p = path.join(runDir, f); if (fs.existsSync(p) && /"reason":"length"/.test(fs.readFileSync(p, 'utf8').split('\n').filter(Boolean).slice(-3).join())) length = true; }
  return { pass: last === 0 && !length, detail: `exit ${last}${length ? ', stopped on output length' : ''}` };
});
// 2. Deliverables exist and are non-empty.
gate('deliverables', () => { const miss = (spec.deliverables || []).filter(f => !fs.existsSync(path.join(wt, f)) || fs.statSync(path.join(wt, f)).size === 0);
  return { pass: !miss.length, detail: miss.length ? 'missing: ' + miss.join(', ') : `${(spec.deliverables || []).length} present` }; });
// 3. Only allowed paths changed.
gate('allowed-paths', () => { const re = (spec.allowed || []).map(glob); const bad = changed.filter(f => !re.some(r => r.test(f)));
  return { pass: !bad.length, detail: bad.length ? 'outside scope: ' + bad.slice(0, 8).join(', ') : `${changed.length} files in scope` }; });
// 4. Public-content check on changed files.
gate('public-content', () => { const pats = [/\/config\//, /\/tmp\/[A-Za-z]/, /\/home\/[a-z]/, /\/root\//, /\b(\d{1,3}\.){3}\d{1,3}\b/, /sk-[A-Za-z0-9]{16,}/, /ghp_[A-Za-z0-9]{20,}/, /github_pat_/, /BEGIN [A-Z ]*PRIVATE KEY/, /tencent-coding-plan|tailscale|\.gemini\/|\.codex\//i];
  const hits = []; for (const f of changed) { const p = path.join(wt, f); if (!fs.existsSync(p) || /\.(png|jpg|webp|wasm|pck)$/i.test(f)) continue;
    fs.readFileSync(p, 'utf8').split('\n').forEach((l, i) => { if (pats.some(r => r.test(l)) && !/127\.0\.0\.1|0\.0\.0\.0|config_version|version=/.test(l)) hits.push(`${f}:${i + 1}`); }); }
  return { pass: !hits.length, detail: hits.length ? 'host/secret pattern at ' + hits.slice(0, 6).join(', ') : 'clean' }; });

// Type-specific gates.
for (const g of (spec.gates || []).filter(g => g !== 'ci')) { // 'ci' is enforced by the pipeline after local gates
  if (g === 'godot-tests') gate('godot-tests', () => {
    const bin = process.env.GODOT_BIN; if (!bin) return { pass: false, detail: 'GODOT_BIN not set (CI runs this gate)' };
    spawnSync(bin, ['--headless', '--import'], { cwd: path.join(wt, 'game'), timeout: 300000 });
    const r = spawnSync(bin, ['--headless', '--path', '.', '-s', 'res://tests/run_tests.gd'], { cwd: path.join(wt, 'game'), encoding: 'utf8', timeout: 600000 });
    const line = (r.stdout.match(/^.*\d+ checks, \d+ failures.*$/m) || ['no summary line'])[0];
    return { pass: r.status === 0 && / 0 failures/.test(line), detail: line };
  });
  if (g === 'png-assets') gate('png-assets', () => {
    const dir = path.join(wt, spec.png?.dir || 'game/assets'); const opaque = new Set(spec.png?.opaque || []); const problems = []; let bytes = 0, n = 0;
    const walk = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith('.png') ? [path.join(d, e.name)] : []);
    for (const f of walk(dir)) { n++; const rel = path.relative(dir, f); const info = pngInfo(f); bytes += fs.statSync(f).size;
      const want = spec.png?.sizes?.[rel]; if (want && want !== `${info.w}x${info.h}`) problems.push(`${rel} is ${info.w}x${info.h}, want ${want}`);
      if (opaque.has(rel)) continue; if (info.ct !== 6) problems.push(`${rel} has no alpha`); else if (info.corners.some(a => a !== 0)) problems.push(`${rel} corners not transparent`); }
    const budget = spec.png?.budgetBytes; if (budget && bytes > budget) problems.push(`total ${bytes} B > budget ${budget} B`);
    return { pass: !problems.length && n > 0, detail: problems.length ? problems.slice(0, 6).join('; ') : `${n} PNGs ok, ${bytes} B` };
  });
  if (g === 'doc-sections') gate('doc-sections', () => { const miss = [];
    for (const [f, heads] of Object.entries(spec.docSections || {})) { const t = fs.existsSync(path.join(wt, f)) ? fs.readFileSync(path.join(wt, f), 'utf8') : '';
      for (const h of heads) if (!new RegExp('^#+ .*' + h.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'mi').test(t)) miss.push(`${f}: "${h}"`); }
    return { pass: !miss.length, detail: miss.length ? 'missing sections ' + miss.join(', ') : 'all sections present' }; });
  if (g === 'result-json') gate('result-json', () => { const p = path.join(wt, 'scratch/result.json'); const r = JSON.parse(fs.readFileSync(p, 'utf8'));
    const ok = ['status', 'summary', 'claims'].every(k => k in r); return { pass: ok && r.status === 'done', detail: `status=${r.status}; ${String(r.summary).slice(0, 140)}` }; });
}

function pngInfo(f) { const b = fs.readFileSync(f); let o = 8, ihdr, idat = []; while (o < b.length) { const n = b.readUInt32BE(o), t = b.toString('ascii', o + 4, o + 8); if (t === 'IHDR') ihdr = b.subarray(o + 8, o + 8 + n); if (t === 'IDAT') idat.push(b.subarray(o + 8, o + 8 + n)); o += 12 + n; }
  const w = ihdr.readUInt32BE(0), h = ihdr.readUInt32BE(4), ct = ihdr[9]; if (ct !== 6 || ihdr[8] !== 8) return { w, h, ct, corners: [] };
  const raw = zlib.inflateSync(Buffer.concat(idat)), st = w * 4, out = Buffer.alloc(h * st);
  for (let y = 0; y < h; y++) { const ft = raw[y * (st + 1)]; for (let x = 0; x < st; x++) { const v0 = raw[y * (st + 1) + 1 + x], a = x >= 4 ? out[y * st + x - 4] : 0, u = y ? out[(y - 1) * st + x] : 0, c = x >= 4 && y ? out[(y - 1) * st + x - 4] : 0;
    let v = v0; if (ft === 1) v += a; else if (ft === 2) v += u; else if (ft === 3) v += (a + u) >> 1; else if (ft === 4) { const p = a + u - c, pa = Math.abs(p - a), pb = Math.abs(p - u), pc = Math.abs(p - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? u : c; } out[y * st + x] = v & 255; } }
  const al = (x, y) => out[y * st + x * 4 + 3]; return { w, h, ct, corners: [al(0, 0), al(w - 1, 0), al(0, h - 1), al(w - 1, h - 1)] }; }

const pass = results.every(r => r.pass);
const digest = `${spec.id} ${pass ? 'PASS' : 'FAIL'} — ` + results.map(r => `${r.pass ? '✓' : '✗'} ${r.gate}${r.pass ? '' : ': ' + r.detail}`).join(' · ');
fs.mkdirSync(path.join(wt, 'scratch'), { recursive: true });
fs.writeFileSync(path.join(wt, 'scratch/verify.json'), JSON.stringify({ task: spec.id, pass, results, changed }, null, 2));
console.log(digest);
process.exit(pass ? 0 : 1);
