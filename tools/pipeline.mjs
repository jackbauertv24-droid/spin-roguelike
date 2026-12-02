// Rules-based task pipeline: worktree -> brief -> agent -> gates -> (retry once) -> commit+merge+push -> digest.
// Zero LLM tokens for the coordinator. Usage:
//   node tools/pipeline.mjs run <T..> [<T..> ...]   run tasks; each starts when its deps are merged (parallel where possible)
// Paths: tasks/<id>.json (spec), tasks/<id>.md (brief). Private host settings come from env (see WORKFLOW.md):
//   PIPE_HOME (folder holding repo/, wt/, runs/), GODOT_BIN, OPENCODE_MODEL, BRIEF_PRIVATE_NOTE,
//   SESSION_TOKEN_CAP (default 3000000), PIPE_POLL_MS (default 15000).
//
// Rules enforced here (see WORKFLOW.md §4c):
//  - one runner per task (lock file with pid);
//  - resume a role's session only within the same milestone and below SESSION_TOKEN_CAP;
//  - quota errors mark the agent unavailable until its reset time; tasks then use a fallback agent or wait;
//  - QA tasks: FAIL rows in the report spawn one fix task + one re-check task (max one round); NOT OBSERVED rows are logged.
import fs from 'fs'; import path from 'path'; import { execSync, spawn } from 'child_process';
const HOME = process.env.PIPE_HOME; if (!HOME) { console.error('PIPE_HOME not set'); process.exit(2); }
const REPO = path.join(HOME, 'repo'), WT = path.join(HOME, 'wt'), RUNS = path.join(HOME, 'runs'), LOCKS = path.join(RUNS, 'locks');
const STATE = path.join(RUNS, 'state.json'), DIGEST = path.join(RUNS, 'digest.log'), SESS = path.join(RUNS, 'sessions.json'), QUOTA = path.join(RUNS, 'quota.json');
const CAP = +(process.env.SESSION_TOKEN_CAP || 3000000), POLL = +(process.env.PIPE_POLL_MS || 15000);
const FALLBACK = { agy: 'codex', codex: 'agy' };
fs.mkdirSync(LOCKS, { recursive: true });
const sh = (c, cwd = REPO) => execSync(c, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const rd = (f, d) => { try { return fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : d; } catch { return d; } };
const wr = (f, v) => { fs.writeFileSync(f + '.tmp', JSON.stringify(v, null, 2)); fs.renameSync(f + '.tmp', f); };
const now = () => new Date().toTimeString().slice(0, 8);
const log = m => { const line = `${new Date().toLocaleDateString('en-CA')} ${now()} ${m}`; fs.appendFileSync(DIGEST, line + '\n'); console.log(line); };
const sleep = ms => new Promise(r => setTimeout(r, ms));
const alive = pid => { try { process.kill(pid, 0); return true; } catch { return false; } };

// Cross-process safe read-modify-write of small JSON files.
function update(file, fn) {
  const lk = file + '.lock';
  for (let i = 0; i < 200; i++) { try { fs.writeFileSync(lk, String(process.pid), { flag: 'wx' }); break; }
    catch { const p = +fs.readFileSync(lk, 'utf8') || 0; if (p && !alive(p)) fs.rmSync(lk, { force: true }); else execSync('sleep 0.05'); } }
  try { const v = fn(rd(file, {})); wr(file, v); return v; } finally { fs.rmSync(lk, { force: true }); }
}
const state = () => rd(STATE, {});
const setState = (id, s) => update(STATE, st => ({ ...st, [id]: { ...(st[id] || {}), ...s, at: new Date().toISOString() } }));

// Task lock: one runner per task.
function lockTask(id) {
  const f = path.join(LOCKS, id + '.lock');
  try { fs.writeFileSync(f, String(process.pid), { flag: 'wx' }); return true; }
  catch { const p = +fs.readFileSync(f, 'utf8') || 0; if (p && alive(p) && p !== process.pid) return false; fs.writeFileSync(f, String(process.pid)); return true; }
}
const unlockTask = id => fs.rmSync(path.join(LOCKS, id + '.lock'), { force: true });

// Quota registry.
function quotaUntil(agent) { const q = rd(QUOTA, {})[agent]; return q && new Date(q.until) > new Date() ? new Date(q.until) : null; }
function parseReset(text) {
  let m = text.match(/Resets in (?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?/i);
  if (m && (m[1] || m[2] || m[3])) return new Date(Date.now() + ((+m[1] || 0) * 3600 + (+m[2] || 0) * 60 + (+m[3] || 0)) * 1000);
  m = text.match(/try again at (\d{1,2}):(\d{2})\s*(AM|PM)/i);
  if (m) { let h = +m[1] % 12 + (m[3].toUpperCase() === 'PM' ? 12 : 0); const d = new Date(); d.setHours(h, +m[2], 0, 0); if (d < new Date()) d.setDate(d.getDate() + 1); return d; }
  return new Date(Date.now() + 3600 * 1000); // unknown: assume 1 h
}
const attemptStart = {}; // runDir -> {file: byte offset} at the start of the latest attempt
function quotaHit(runDir) {
  for (const f of ['run.err', 'run.json', 'run.log']) { const p = path.join(runDir, f); if (!fs.existsSync(p)) continue;
    const t = fs.readFileSync(p).subarray(attemptStart[runDir]?.[f] || 0).toString('utf8').slice(-6000);
    if (/RESOURCE_EXHAUSTED|quota reached|usage limit|rate limit reached/i.test(t)) return parseReset(t); }
  return null;
}
function markQuota(agent, until) { update(QUOTA, q => ({ ...q, [agent]: { until: until.toISOString(), at: new Date().toISOString() } })); }

function brief(spec, extra = '') {
  const own = spec.briefText ?? fs.readFileSync(path.join(REPO, 'tasks', spec.id + '.md'), 'utf8');
  return `${own}

## Pipeline rules (apply to every task)
- Work only inside your current directory (a git worktree). Change only these paths: ${spec.allowed.join(', ')}. Scratch files go in scratch/ (never committed).
- Deliverables that must exist: ${spec.deliverables.join(', ')}.
- No git commit/push or other git changes, no installs, no system-wide commands, no searching outside this folder.
- Public repo: never write absolute paths, hostnames, IPs, account names or secrets into committed files.
- Automatic gates will check your work: ${['deliverables', 'allowed-paths', 'public-content', ...(spec.gates || [])].join(', ')}. Make sure they pass.
- Finish by writing scratch/result.json: {"status":"done"|"blocked","summary":"<2 sentences>","claims":[{"claim":"...","evidence":"<command or file that proves it>"}],"open_issues":["..."]}.
${spec.qa ? `- QA report format: a Markdown table with one row per checked item and a verdict cell of exactly **PASS**, **FAIL** or **NOT OBSERVED**, plus the proving screenshot. FAIL rows automatically become fix tasks, so describe each FAIL precisely.` : ''}
${process.env.BRIEF_PRIVATE_NOTE ? '- ' + process.env.BRIEF_PRIVATE_NOTE : ''}
${extra}`;
}

function runAgent(spec, wt, runDir, prompt, resumeId) {
  fs.mkdirSync(runDir, { recursive: true });
  fs.appendFileSync(path.join(runDir, 'run.meta'), `start ${now()} ${spec.agent}${resumeId ? ' resume ' + resumeId : ''}\n`);
  attemptStart[runDir] = Object.fromEntries(['run.err', 'run.json', 'run.log'].map(f => [f, fs.existsSync(path.join(runDir, f)) ? fs.statSync(path.join(runDir, f)).size : 0]));
  let cmd, args;
  if (spec.agent === 'codex') { cmd = 'codex'; args = resumeId
      ? ['exec', 'resume', resumeId, '--dangerously-bypass-approvals-and-sandbox', '--skip-git-repo-check', '-o', path.join(runDir, 'last-message.txt'), prompt]
      : ['exec', '--skip-git-repo-check', '-C', wt, '--dangerously-bypass-approvals-and-sandbox', '-c', 'tools.web_search=true', '-o', path.join(runDir, 'last-message.txt'), prompt]; }
  else if (spec.agent === 'agy') { cmd = 'agy'; args = ['-p', prompt, '--add-dir', wt, '--mode', 'accept-edits', '--output-format', 'json', ...(resumeId ? ['--conversation', resumeId] : [])]; }
  else if (/^shell/.test(spec.agent)) { cmd = 'bash'; args = ['-c', spec.command]; } // test agents (shell, shell-a, ...): run spec.command in the worktree
  else throw new Error('unsupported agent ' + spec.agent);
  return new Promise(res => {
    const outName = spec.agent === 'agy' ? 'run.json' : 'run.log';
    const out = fs.openSync(path.join(runDir, outName), 'a'), err = fs.openSync(path.join(runDir, 'run.err'), 'a');
    const p = spawn('timeout', ['2700', cmd, ...args], { cwd: wt, stdio: ['ignore', out, spec.agent === 'agy' ? err : out],
      env: { ...process.env, PIPE_PROMPT: prompt, PIPE_RUN_DIR: runDir, PIPE_AGENT: spec.agent, PIPE_RESUME: resumeId || '' } });
    p.on('exit', code => { fs.appendFileSync(path.join(runDir, 'run.meta'), `exit ${code} end ${now()}\n`); res(code); });
  });
}
function sessionOf(agent, runDir) {
  try { if (agent === 'codex') return [...fs.readFileSync(path.join(runDir, 'run.log'), 'utf8').matchAll(/session id: (\S+)/g)].pop()?.[1];
    if (agent === 'agy') { const j = fs.readFileSync(path.join(runDir, 'run.json'), 'utf8').trim().split('\n').pop(); return JSON.parse(j).conversation_id; }
    if (/^shell/.test(agent)) return `${agent}-session`; } catch {}
  return null;
}
function tokensOf(agent, runDir) {
  try { if (agent === 'codex') { const m = [...fs.readFileSync(path.join(runDir, 'run.log'), 'utf8').matchAll(/tokens used\s*\n\s*([\d,]+)/g)].pop(); return m ? +m[1].replace(/,/g, '') : 0; }
    if (agent === 'agy') { const u = JSON.parse(fs.readFileSync(path.join(runDir, 'run.json'), 'utf8').trim().split('\n').pop()).usage; return (u.total_tokens || 0) + (u.cache_read_tokens || 0); }
    if (/^shell/.test(agent)) return +(process.env.PIPE_TEST_TOKENS || 0); } catch {}
  return 0;
}
function verify(spec, wt, runDir) {
  const tmp = path.join(RUNS, spec.id, 'spec.json'); fs.mkdirSync(path.dirname(tmp), { recursive: true }); fs.writeFileSync(tmp, JSON.stringify(spec));
  try { return { pass: true, digest: sh(`node tools/verify.mjs ${tmp} ${wt} --base main --run-dir ${runDir}`) }; }
  catch (e) { return { pass: false, digest: (e.stdout || String(e)).trim() }; }
}

// Pick the agent and session for a task, honouring quotas, fallbacks and session caps.
async function chooseAgent(spec) {
  for (;;) {
    const until = quotaUntil(spec.agent);
    if (!until) break;
    const fb = spec.fallback === null ? null : (spec.fallback || FALLBACK[spec.agent]);
    if (fb && !quotaUntil(fb)) { log(`${spec.id} QUOTA ${spec.agent} out until ${until.toTimeString().slice(0, 5)} -> using ${fb}`); spec.agent = fb; spec.session = 'fresh'; break; }
    log(`${spec.id} WAIT all candidate agents out of quota; ${spec.agent} back at ${until.toTimeString().slice(0, 5)}`);
    await sleep(Math.max(POLL, Math.min(until - Date.now() + 5000, 15 * 60000)));
  }
  const role = `${spec.agent}:${spec.role}`, s = rd(SESS, {})[role];
  let resume = null;
  if (spec.session === 'resume' && s?.id) {
    if (spec.milestone && s.milestone && s.milestone !== spec.milestone) log(`${spec.id} FRESH ${role}: new milestone ${spec.milestone} (session was ${s.milestone})`);
    else if ((s.tokens || 0) >= CAP) log(`${spec.id} FRESH ${role}: session at ${s.tokens} tokens >= cap ${CAP}`);
    else resume = s.id;
  }
  return { role, resume };
}
function recordSession(spec, role, runDir, resumed) {
  const id = sessionOf(spec.agent, runDir); if (!id) return null;
  const t = tokensOf(spec.agent, runDir);
  update(SESS, all => { const prev = all[role]; const same = resumed && prev?.id === id;
    return { ...all, [role]: { id, milestone: spec.milestone || prev?.milestone || null, tokens: (same ? prev.tokens || 0 : 0) + t, at: new Date().toISOString() } }; });
  return id;
}

// CI gate: the task branch is committed and pushed; GitHub Actions builds and tests it (no deploy); we wait for the result.
async function ciGate(spec, wt, branch) {
  if (process.env.PIPE_CI === '0') return { pass: true, digest: 'ci skipped (PIPE_CI=0)' };
  sh(`git add -A -- ${spec.allowed.map(a => `':(glob)${a}'`).join(' ')}`, wt);
  try { sh(`git commit -q -m ${JSON.stringify(`${spec.id} (${spec.agent}, ${spec.role}): ${spec.title || ''} [ci candidate]`)}`, wt); } catch {}
  const sha = sh('git rev-parse HEAD', wt); sh(`git push -q -f origin ${branch}`, wt);
  const deadline = Date.now() + 40 * 60000; let run = null;
  while (Date.now() < deadline) {
    let runs = []; try { runs = JSON.parse(sh(`gh run list --commit ${sha} --json databaseId,status,conclusion,workflowName -L 20`)); } catch {}
    // Wait until every workflow run for this commit has completed; the gate fails if any of them failed.
    if (runs.length && runs.every(r => r.status === 'completed')) { const bad = runs.find(r => r.conclusion !== 'success' && r.conclusion !== 'skipped');
      run = bad ? { ...bad, status: 'completed' } : { status: 'completed', conclusion: 'success', databaseId: runs.map(r => `${r.workflowName}:${r.databaseId}`).join(',') }; break; }
    await sleep(Math.max(POLL, 20000));
  }
  if (run?.status !== 'completed') return { pass: false, digest: `${spec.id} CI timeout for ${sha.slice(0, 7)}` };
  if (run.conclusion === 'success') return { pass: true, digest: `CI ✓ ${sha.slice(0, 7)} run ${run.databaseId}` };
  let tail = ''; try { tail = sh(`gh run view ${run.databaseId} --log-failed`).split('\n').slice(-40).map(l => l.replace(/^[^\t]*\t[^\t]*\t\S+ /, '')).join('\n'); } catch {}
  return { pass: false, digest: `${spec.id} CI ✗ ${run.conclusion} run ${run.databaseId}`, detail: tail };
}

let mergeLock = Promise.resolve();
const merge = fn => (mergeLock = mergeLock.then(fn, fn));

// QA follow-up: FAIL rows -> one fix task + one re-check (only for first-round QA).
function qaFollowUp(spec) {
  const rep = path.join(REPO, spec.qa.report); if (!fs.existsSync(rep)) return [];
  const rows = fs.readFileSync(rep, 'utf8').split('\n').filter(l => l.startsWith('|'));
  const fails = rows.filter(l => /\*\*FAIL\*\*/i.test(l)), unseen = rows.filter(l => /\*\*NOT OBSERVED\*\*/i.test(l));
  if (unseen.length) log(`${spec.id} COVERAGE ${unseen.length} item(s) NOT OBSERVED in ${spec.qa.report}`);
  const ratio = rows.length ? unseen.length / (fails.length + unseen.length + rows.filter(l => /\*\*PASS\*\*/i.test(l)).length || 1) : 0;
  if (!fails.length && unseen.length && ratio > (spec.qa.maxUnobserved ?? 0.25) && spec.qa.round !== 'recheck' && spec.qa.round !== 'coverage') {
    const cId = `${spec.id}C`, list = unseen.map(l => '- ' + l.replace(/\s+/g, ' ').slice(0, 400)).join('\n');
    const c = { ...spec, id: cId, title: `Coverage re-check for ${spec.id}`, deps: [], session: 'fresh', qa: { ...spec.qa, report: `reports/${cId}.md`, round: 'coverage' },
      allowed: [...new Set([...(spec.allowed || []), `reports/${cId}.md`])], deliverables: [`reports/${cId}.md`], generatedFrom: spec.id };
    delete c.briefText; if (/^shell/.test(spec.agent)) c.command = spec.qa.coverageCommand;
    const md = `# ${cId} — Cover the items ${spec.id} could not observe (QA)\n\nThese acceptance items were NOT OBSERVED:\n${list}\n\nFor EACH item, drive the live build yourself (use the QA URL hooks, targeted touch input, page reloads and storage reads as needed) and capture the screenshot or log that proves it. Do not rely on CI storyboards. Write reports/${cId}.md with the same table format (**PASS** / **FAIL** / **NOT OBSERVED** + proof). Keep NOT OBSERVED only for items that are genuinely impossible to observe in a browser, and say why.\n`;
    fs.writeFileSync(path.join(REPO, 'tasks', cId + '.json'), JSON.stringify(c, null, 2)); fs.writeFileSync(path.join(REPO, 'tasks', cId + '.md'), md);
    sh(`git add tasks/${cId}.* && git commit -q -m ${JSON.stringify(`Pipeline: coverage re-check ${cId} (${unseen.length} items not observed in ${spec.id})\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)} && git push -q`);
    log(`${spec.id} QA-COVERAGE ${unseen.length}/${rows.length} not observed -> queued ${cId}`); return [cId];
  }
  if (!fails.length || spec.qa.round === 'recheck') { if (fails.length) log(`${spec.id} QA-STILL-FAILING ${fails.length} item(s) after one fix round — needs a decision`); return []; }
  const fixId = `${spec.id}F`, reId = `${spec.id}R`, list = fails.map(l => '- ' + l.replace(/\s+/g, ' ').slice(0, 600)).join('\n');
  const fix = { id: fixId, title: `Fix QA failures from ${spec.id}`, agent: spec.qa.fixAgent || 'codex', role: 'engineer', session: 'resume', milestone: spec.milestone,
    allowed: spec.qa.fixAllowed || ['game/**', `reports/${fixId}.md`, 'docs/roles/engineer.md'], deliverables: [`reports/${fixId}.md`],
    gates: spec.qa.fixGates || ['godot-tests', 'result-json'], generatedFrom: spec.id };
  const re = { ...spec, id: reId, title: `Re-check ${spec.id} failures`, deps: [fixId], session: 'resume', qa: { ...spec.qa, report: `reports/${reId}.md`, round: 'recheck' },
    allowed: [...new Set([...(spec.allowed || []), `reports/${reId}.md`])], deliverables: [`reports/${reId}.md`], generatedFrom: spec.id };
  delete re.briefText; delete re.command;
  const fixMd = `# ${fixId} — Fix the QA failures from ${spec.id} (engineer)\n\nQA report ${spec.qa.report} marked these items FAIL:\n${list}\n\nFix each in the game code with the smallest change. Add a test where the fix is testable. Write reports/${fixId}.md: each failure, the fix, how verified.\n`;
  const reMd = `# ${reId} — Re-check the items that FAILED in ${spec.id} (QA)\n\nA fix task (${fixId}) has been merged. Wait until the live build includes it, then re-check ONLY these items, with screenshots:\n${list}\n\nWrite reports/${reId}.md with the same table format (PASS / FAIL / NOT OBSERVED per item).\n`;
  if (/^shell/.test(spec.agent)) { fix.agent = spec.agent; fix.command = spec.qa.fixCommand; re.command = spec.qa.recheckCommand; fix.fallback = null; re.fallback = null; }
  for (const [t, md] of [[fix, fixMd], [re, reMd]]) { fs.writeFileSync(path.join(REPO, 'tasks', t.id + '.json'), JSON.stringify(t, null, 2)); fs.writeFileSync(path.join(REPO, 'tasks', t.id + '.md'), md); }
  sh(`git add tasks/${fixId}.* tasks/${reId}.* && git commit -q -m ${JSON.stringify(`Pipeline: QA follow-up ${fixId} and ${reId} from ${spec.id} FAIL rows\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)} && git push -q`);
  log(`${spec.id} QA-FAIL ${fails.length} item(s) -> queued ${fixId}, ${reId}`);
  return [fixId, reId];
}

// Isolated "fresh eyes" task: no repo, no docs — only prepared inputs (e.g. screenshots). Graded by a rubric; the
// answer and verdict are recorded in reports/<id>.md on main (docs-only, so no CI run).
async function runIsolated(spec) {
  const id = spec.id, dir = path.join(RUNS, id, 'work'), runDir = path.join(RUNS, id);
  fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir, { recursive: true });
  if (spec.prepare) sh(spec.prepare, dir);
  const prompt = (spec.briefText ?? fs.readFileSync(path.join(REPO, 'tasks', id + '.md'), 'utf8')) + '\n\nWork only in the current directory. Do not read anything outside it, do not browse the web. Write your answer to answer.json.';
  let { role, resume } = await chooseAgent(spec); setState(id, { status: 'running', agent: spec.agent });
  log(`${id} START ${role} (isolated, no repo access)`);
  await runAgent(spec, dir, runDir, prompt, null);
  const q = quotaHit(runDir); if (q) { markQuota(spec.agent, q); ({ role } = await chooseAgent(spec)); log(`${id} START ${role} (after quota)`); await runAgent(spec, dir, runDir, prompt, null); }
  const specFile = path.join(runDir, 'spec.json'); fs.writeFileSync(specFile, JSON.stringify(spec));
  let digest, pass;
  try { digest = sh(`node tools/comprehension-grade.mjs ${path.join(dir, 'answer.json')} ${specFile}`); pass = true; }
  catch (e) { digest = (e.stdout || String(e)).trim().split('\n')[0]; pass = false; }
  const ans = rd(path.join(dir, 'answer.json'), {});
  await merge(() => { fs.writeFileSync(path.join(REPO, 'reports', id + '.md'), `# ${id} — ${spec.title}\n\nAgent: ${spec.agent}, isolated (no repo, no docs). Inputs: ${spec.inputsNote || 'see task'}.\n\n**Verdict:** ${digest}\n\n\`\`\`json\n${JSON.stringify(ans, null, 2)}\n\`\`\`\n`);
    sh(`git add reports/${id}.md && git commit -q -m ${JSON.stringify(`${id}: ${spec.title} — ${pass ? 'PASS' : 'FAIL'}\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)} && git push -q`); });
  setState(id, { status: pass || spec.expectFail ? 'merged' : 'escalated', comprehension: pass }); log(`${id} ${pass ? 'COMPREHENSION-PASS' : 'COMPREHENSION-FAIL'} ${digest}`);
}

async function runTask(id) {
  if (!lockTask(id)) { log(`${id} SKIP already running in another runner`); return; }
  try {
    if (state()[id]?.status === 'merged') { log(`${id} SKIP already merged`); return; }
    const spec = rd(path.join(REPO, 'tasks', id + '.json'), null); if (!spec) throw new Error(`tasks/${id}.json missing or not valid JSON`);
    if (spec.isolated) { for (const d of spec.deps || []) while (state()[d]?.status !== 'merged') { if (['escalated', 'blocked'].includes(state()[d]?.status)) { setState(id, { status: 'blocked' }); log(`${id} BLOCKED (dep ${d})`); return; } await sleep(POLL); } return await runIsolated(spec); }
    for (const d of spec.deps || []) while (state()[d]?.status !== 'merged') {
      if (['escalated', 'blocked'].includes(state()[d]?.status)) { setState(id, { status: 'blocked' }); log(`${id} BLOCKED (dep ${d} ${state()[d].status})`); return; }
      await sleep(POLL); }
    let { role, resume } = await chooseAgent(spec);
    const wt = path.join(WT, `${id}`), runDir = path.join(RUNS, id), branch = `t-${id.toLowerCase()}`;
    if (!fs.existsSync(wt)) { try { sh(`git branch -q -D ${branch}`); } catch {} sh(`git worktree add -q -b ${branch} ${wt} main`); }
    fs.mkdirSync(path.join(wt, 'scratch'), { recursive: true });
    fs.writeFileSync(path.join(wt, 'scratch/brief.md'), brief(spec));
    const prompt = `Read scratch/brief.md in ${wt} and follow it exactly. Work only inside ${wt}.`;
    setState(id, { status: 'running', agent: spec.agent, role: spec.role, resume: !!resume }); log(`${id} START ${role}${resume ? ' (resumed session)' : ''}`);
    await runAgent(spec, wt, runDir, prompt, resume);
    let q = quotaHit(runDir);
    if (q) { markQuota(spec.agent, q); log(`${id} QUOTA ${spec.agent} exhausted until ${q.toTimeString().slice(0, 5)}`);
      ({ role, resume } = await chooseAgent(spec)); fs.writeFileSync(path.join(wt, 'scratch/brief.md'), brief(spec));
      log(`${id} START ${role} (after quota)`); await runAgent(spec, wt, runDir, prompt, resume); }
    let sid = recordSession(spec, role, runDir, !!resume);
    let v = verify(spec, wt, runDir);
    if (!v.pass && (q = quotaHit(runDir))) { markQuota(spec.agent, q); setState(id, { status: 'escalated' }); log(`${id} ESCALATE quota exhausted for ${spec.agent} and no fallback left`); return; }
    const res0 = rd(path.join(wt, 'scratch/result.json'), {});
    if (!v.pass && res0.status === 'blocked') { setState(id, { status: 'escalated' }); log(`${id} ESCALATE agent reported blocked: ${String(res0.summary || '').slice(0, 300)}`); return; }
    if (!v.pass && sid) { log(`${id} RETRY ${v.digest}`);
      await runAgent(spec, wt, runDir, `The automatic gates FAILED for your task:\n${v.digest}\nFix exactly these problems in ${wt} (see scratch/verify.json for details), keep everything else, then update scratch/result.json. Do not mark the task done unless the work itself is done; if you cannot do it, keep status "blocked" and say why.`, /^shell/.test(spec.agent) ? sid : sid);
      recordSession(spec, role, runDir, true); v = verify(spec, wt, runDir); }
    if (!v.pass) { setState(id, { status: 'escalated' }); log(`${id} ESCALATE ${v.digest}`); return; }
    const touchesBuild = (spec.allowed || []).some(a => !/^(docs|reports|tasks)\//.test(a) && !/\.md$/.test(a));
    if ((spec.gates || []).includes('ci') && !touchesBuild) log(`${id} CI-SKIP docs-only task (CI ignores these paths)`);
    if ((spec.gates || []).includes('ci') && touchesBuild) {
      log(`${id} CI-WAIT local gates passed; waiting for GitHub Actions on ${branch}`);
      let c = await ciGate(spec, wt, branch);
      if (!c.pass && sid) { log(`${id} RETRY ${c.digest}`);
        fs.writeFileSync(path.join(wt, 'scratch/ci-failure.txt'), c.detail || c.digest);
        await runAgent(spec, wt, runDir, `GitHub Actions FAILED on your task branch (${c.digest}). The failing log tail is in scratch/ci-failure.txt. Fix the cause in ${wt}, keep everything else, update scratch/result.json.`, /^shell/.test(spec.agent) ? sid : sid);
        recordSession(spec, role, runDir, true); v = verify(spec, wt, runDir); c = v.pass ? await ciGate(spec, wt, branch) : c; }
      if (!v.pass || !c.pass) { setState(id, { status: 'escalated' }); log(`${id} ESCALATE ${v.pass ? c.digest : v.digest}`); return; }
      v.digest += ' · ' + c.digest;
    }
    await merge(() => {
      sh(`git add -A -- ${spec.allowed.map(a => `':(glob)${a}'`).join(' ')}`, wt);
      const summary = rd(path.join(wt, 'scratch/result.json'), {}).summary || '';
      sh(`git commit -q --allow-empty -m ${JSON.stringify(`${id} (${spec.agent}, ${spec.role}): ${spec.title || ''}\n\n${summary}\n\nGates: ${v.digest}\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)}`, wt);
      sh(`git merge -q --no-ff ${branch} -m ${JSON.stringify(`Merge ${id}: ${spec.title || ''} (pipeline, gates passed)\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)}`);
      sh('git push -q'); sh(`git worktree remove --force ${wt}`); sh(`git branch -q -D ${branch}`); try { sh(`git push -q origin --delete ${branch}`); } catch {}
    });
    setState(id, { status: 'merged' }); log(`${id} MERGED ${v.digest}`);
    if (spec.qa) { const next = await merge(() => qaFollowUp(spec)); if (next?.length) await Promise.all(next.map(n => runTask(n))); }
  } finally { unlockTask(id); }
}

const [cmd, ...ids] = process.argv.slice(2);
if (cmd === 'run') { await Promise.all(ids.map(id => runTask(id).catch(e => { setState(id, { status: 'escalated' }); unlockTask(id); log(`${id} ERROR ${String(e.message).split('\n')[0]}`); }))); }
else console.log('usage: node tools/pipeline.mjs run <task-id>...');
