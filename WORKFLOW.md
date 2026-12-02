# Multi-agent workflow playbook

Living document. **Main objective of this project: find the best workflow for making several AI subscriptions work on one goal.** The game is the test case. Update this file after every task with what was learned, and reuse it for future projects.

Public-safe: it contains no secrets and no host, network or setup details. Those live in a private notes file outside the repo.

Last updated: 2026-11-30 (Stage 0, research rounds 1–2 complete).

---

## 1. The team

| Agent | CLI | Strengths (observed) | Weaknesses (observed) | Current role |
|---|---|---|---|---|
| **Claude** (Opus 5.5) | Claude Code | Coordination, shell, git/gh, CI, web search, reads images | Cannot generate images; context fills if every report is pasted in | Coordinator, integrator, reviewer |
| **agy** (Gemini 4) | `agy` 1.5.18 (Antigravity) | Image generation (tested), web search, vision, thorough, self-checks, can run Godot and a headless browser | Slow (~10 min for research); wanders (searched the whole filesystem, wrote a test image to its private folder); images are opaque JPEG | Designer |
| **Codex** (GPT-6) | `codex` 0.172 | Very fast (1–4 min), cites sources, follows file rules exactly; **image generation with real transparent PNGs** (tested), records its prompts | Its OS sandbox may be unavailable on some hosts (it then runs unsandboxed) | Engineer, artist |
| **OpenCode** | `opencode` 1.18.30 (one configured provider; free OpenCode models also available) | Fine on small, concrete tasks (writes a file in ~13 s); careful prose in research round 1–2 | **Unreliable on long analytical tasks:** the configured model spent its whole 16k output budget on reasoning and wrote nothing, 3 times in a row (even at `--variant low`); very slow on research (~20 min); no image generation; weak web; no browser | **Suspended** (no role) |

## 2. How to call each agent (non-interactive)

All runs go through `tools/dispatch.sh <agent> <workdir> <outdir> "<prompt>"`. It changes into the workdir, runs the agent, and writes `run.meta` (start, exit code, end) plus logs into `<outdir>`.

| Agent | Command | Notes |
|---|---|---|
| Codex | `codex exec --skip-git-repo-check -C <wd> -s workspace-write -c tools.web_search=true -o <out>/last-message.txt "<prompt>"` | If the sandbox cannot start, every command fails. Then use `--dangerously-bypass-approvals-and-sandbox` with the limits in §5, only with the owner's approval. Resume: `codex exec resume <id>`. |
| agy | `agy -p "<prompt>" --add-dir <wd> --mode accept-edits --output-format json` | The JSON result has `conversation_id`; resume with `--conversation <id>`. Built-in safety monitors check each tool call. Also supports `--model`, `--effort`, `--json-schema`. |
| OpenCode | `opencode run --dir <wd> -m <provider/model> --variant low --auto --format json "<prompt>"` | `--auto` approves its own permission prompts. Resume: `-s <session-id>`. |

## 3. Process rules (decided by the owner)

1. **Roles, not a council.** Each task has one owner by role. Parallelism means different tasks at once, not the same task several times. *Exception:* open-ended idea research, when the owner explicitly asks for every agent's view (done in rounds 1–2).
2. **Questions up front, then autonomy.** Collect open decisions in one batch at the start of a phase; then the coordinator runs the agreed plan end to end (dispatch, gates, merge, next milestone) without pausing. Stop only for a real blocker or a change to the plan. (Replaced "confirm before dispatch" on 12-01.)
3. **Incremental milestones**, each checkpointed to GitHub with a playable build.
4. **No heavy local installs on the coordinator machine.** Official builds run in GitHub Actions.
5. **No code-drawn world art.** All world art is AI-generated.
6. **Public repo hygiene.** No keys or secrets, and no host, network or setup details (paths, hostnames, IPs, machine layout, accounts, installed tools). Those live in a private notes file outside the repo. Scrub agent-written reports and scan every diff before pushing.

## 4. File and work management

- **The git repo is the single source of truth.** Anything that matters ends up there; nothing important lives only in an agent's private folders.
- **One git worktree per task**, owned by one agent, on its own branch: `wt/T<nn>-<agent>-<slug>/`.
- **Coordination records** (brief, logs, session ID, report) live outside git in `runs/T<nn>/`.
- **Committed:** code, final assets, `docs/design.md`, `docs/assets.md`, and a `report.md` per task (scrubbed per rule 3.6). **Not committed:** scratch files and raw generations (kept in a gitignored `scratch/`).
- **Handoffs go through files in the repo**, never through an agent's memory.
- **Claude merges** to `main`, pushes, and CI deploys Pages. Agents never push.
- **Progress:** a `TASKS.md` in the repo listing task, owner, status and report link.

## 4c. The pipeline (rules-based; adopted 12-01)

The coordinator does not hand-run or hand-check routine work. Each task is two files in `tasks/`:
`<id>.json` (agent, role, session mode, deps, allowed paths, deliverables, gates) and `<id>.md` (the brief).
`node tools/pipeline.mjs run <ids...>` then, per task, with zero LLM tokens:

1. waits until its `deps` are merged (independent tasks run in parallel);
2. creates a worktree and writes the brief plus standard pipeline rules;
3. runs the agent (fresh, or resuming the role's session);
4. runs the gates (`tools/verify.mjs`): deliverables, allowed paths, public content, agent finished cleanly,
   plus type gates (`godot-tests`, `png-assets`, `doc-sections`, `result-json`);
5. on failure, sends the gate digest back to the same agent session once and re-verifies;
6. on pass, commits, merges to main, pushes (CI then builds, tests and deploys); on a second failure, **escalates**;
7. appends one line per event to a digest log. **The coordinator reads only the digest**, and opens details only on ESCALATE.

Runner rules added 12-01 (all covered by `tools/pipeline-test.sh`, which runs fake shell agents in a throwaway repo and
runs in CI on every push):
- **One runner per task:** a per-task lock file (pid); a second runner for the same task logs SKIP.
- **Session cap:** a role's session is resumed only when the task is in the same `milestone` as that session and the
  session's accumulated tokens are below `SESSION_TOKEN_CAP`; otherwise the task starts fresh (logged as FRESH).
- **Quota-aware scheduling:** a quota error records the agent as unavailable until its reset time (parsed from the
  error); tasks for it switch to the role's fallback agent (default agy <-> codex; `"fallback": null` disables) or WAIT.
  Quota detection only reads the latest attempt's output.
- **QA closes its own loop:** a QA task (`"qa": {"report": ...}`) whose report has **FAIL** rows spawns one fix task
  and one re-check task automatically; **NOT OBSERVED** rows are logged as COVERAGE; failures that survive one fix
  round are logged as QA-STILL-FAILING for a decision.
- State files are updated atomically under a lock, so several runners can share them.

Every agent ends by writing `scratch/result.json` (status, summary, claims with evidence). Gates verify what can be
checked by machine; the owner's play of each milestone build covers the rest.

## 4d. Testing policy (12-01): cheapest test that can catch the defect, only when the change can cause it

| Layer | Cost | Runs |
|---|---|---|
| Static gates (scope, public content, deliverables, PNG checks, result.json) | ~0, local | every task, before anything else |
| Unit tests + balance simulation (deterministic) | ~25 s | every build-affecting task, on its branch in GitHub Actions (merge gate) |
| Smoke test (boots in a phone browser, no errors) | ~15 s with cached browser | same, branch gate |
| Play-test storyboard (scripted touch play) | ~2.5 min | once per merge to main (deploy evidence), not on task branches |
| **Fresh-eyes comprehension test**: an isolated agent (no repo, no docs) sees only the first screenshots and must state the objective; graded by a keyword rubric | small | at milestones that change the first minute; must pass |
| LLM QA agent | 0.2–1.5M tokens | once per milestone against its acceptance list; follow-ups re-check only FAIL rows |
| Owner plays | human time | real milestones only |

- Docs, reports and task files never trigger a game build (`paths-ignore`); docs-only tasks skip the CI gate.
- Merge gates run in GitHub Actions, not on the coordinator machine, so no local toolchain is needed.
- Measured 12-01: a full CI run took ~4.3 min, of which ~60% was the play-test storyboard and ~25% installing the
  browser; Actions minutes are free for public repos, so the real costs are latency and LLM QA tokens.

## 4a. Agent sessions (hybrid, adopted 12-01)

- **One persistent session per role per milestone.** Follow-up tasks for the same role resume that role's session
  (`codex exec resume <id>`, `agy --conversation <id>`) instead of starting cold. Session IDs are recorded per task
  in the private run records.
- **Fresh session at each milestone boundary**, primed by a short role notes file the agent maintains itself
  (`docs/roles/<role>.md`: key decisions, code or asset map, gotchas). That file is the role's memory between milestones.
- **Measured:** resumed-session tasks are compared with fresh ones in the metrics table (time, tokens).

## 4b. When the coordinator's terminal drops

- Agents run **detached** (`nohup`, own process session) under a **hard timeout** (45 min). They keep working if the
  coordinator's terminal or session dies, and can't run forever.
- All state is on disk: `run.meta` (start/exit/end), agent logs, worktrees, `TASKS.md`. Nothing lives only in the
  coordinator's head. The coordinator's background "waiters" (completion notifications) do die with its session.
- **Rejoining:** a new coordinator session runs the status script (running jobs, task runs, worktrees with
  uncommitted work, main vs origin, open tasks) and picks up from there. Finished agent work just waits in its worktree
  for review and merge.
- Before starting a new coordinator session, make sure the old one is really gone (a dropped terminal can leave it
  running), so two coordinators never merge at once.

## 5. Safety limits for unsandboxed agents

- Work only inside the assigned workdir or worktree; no installs, no system-wide commands, no git push.
- After each run, audit for files changed outside the workdir since the run started (`find -newermt`, excluding agent state folders).
- A separate non-root user or container is the real isolation; consider it when the host allows.

## 6a. Metrics per task

Generated with `node tools/metrics.mjs <runs-dir>` from each run's `run.meta` and agent log, plus manual columns.
"Coordinator" = Claude's effort to brief, review and merge (rough: S < 5 min, M 5–15 min, L > 15 min).

| Task | Agent | Wall (min) | Tokens | Retries | Deliverable OK | Coordinator | Notes |
|---|---|---|---|---|---|---|---|
| T02 design doc | agy | 12.9 | 118,805 (+439,794 cached) | 0 | yes | M | 2,400-word spec, 14-asset list |
| T02-X cross-check | OpenCode | 4.1 + 3.9 + 3.8 | 175,297+ | 2 | **no** | M | reasoning hit output length every time |
| T03 sprite test | Codex | 3.9 | 33,702 | 0 | yes | S | real alpha |
| T04 M1 art | Codex | 11.9 | 156,807 | 0 | yes | S | 14 sprites, 1.0 MB |
| T05 M1 code | Codex | 8.3 | 69,764 | 0 | yes (62 tests pass, CI smoke OK) | S | 1,350 lines; first build playable |
| T09 tuning (**resumed** T05 session) | Codex | 3.3 | 103,076 | 0 | yes (127 tests pass; balance table re-run by coordinator) | S | vs fresh T05: 2.5× faster, 1.5× tokens (context re-sent) |
| T07 play test | agy | 28.0 | 205,185 | 0 | partly: script works, but its report overclaimed a full run that its screenshots don't show | M | tested on live, placeholder and broken builds |

## 6b. Token usage timeline

A private script (it reads each agent's local state) builds a per-event usage timeline: Codex per turn (with its
5-hour and weekly quota %), Claude per message, agy and OpenCode per run. It writes a CSV plus an hourly summary of
total tokens, non-cached tokens and output per agent. Use it to learn each subscription's quota behaviour before
assigning work. First observations (12-01):

- **The coordinator's raw token count is dominated by cache reads** of its long conversation (~46M total, ~0.7M
  non-cached over ~6 h). Long coordinator sessions are expensive even when cached; keep briefs and reports in files.
- **Resuming a Codex session re-sends its whole context each turn** (T09 resumed T05: ~1.8M input, ~95% cached).
  Cheap on quota so far, but watch the context window.
- Codex quota: a heavy hour (art + code, ~6.5M tokens, mostly cached) used ~18% of a 5-hour window and ~1% of the week.
- agy reports only per-run totals; its quota % is not exposed by the CLI.

## 6. Lessons learned (newest last)

| Date | Lesson | Change made |
|---|---|---|
| 11-30 | Codex's OS sandbox could not start on the coordinator machine. It failed on its first command and reported cleanly without changing anything. | Run Codex with no sandbox plus the §5 limits. |
| 11-30 | The same brief sent to every agent was wasted duplicate work for anything except idea gathering. | Rule 3.1. |
| 11-30 | The owner wants to approve each dispatch while the workflow is new. | Rule 3.2. |
| 11-30 | **Launching several agents in one shell line with `&&` and `&` went wrong twice:** later agents started in the wrong directory without their prompt variables, so they never ran. | Always launch through `tools/dispatch.sh`, one call per agent. Check `run.meta` after launch. |
| 11-30 | Detached agent runs aren't tracked by the coordinator's harness. | Start a separate waiter command that polls `run.meta` and notifies on completion. |
| 11-30 | Capability self-reports differ in reliability: agy **tested** image generation, Codex only **claimed** it, OpenCode honestly said no. | Verify claimed capabilities with a small test before assigning a role. |
| 11-30 | agy's image output is a 1024² JPEG with no transparency; sprites need a background-removal step. | The art pipeline must include cut-out, or use Codex if its transparent-PNG claim holds. |
| 11-30 | Speed on the same research brief: Codex ~1 min, OpenCode ~6 min, agy ~10 min. | Put slow, thorough agents on tasks off the critical path. |
| 11-30 | A brief that doesn't state the real goal produces the wrong answers: round 1 optimised for "easy to build", the owner wanted "viral". | Every brief states the primary goal first. |
| 11-30 | Each agent keeps state in its own home-dir folders; deliverables can get lost there (agy's test image). | Briefs name an explicit output folder; only work there counts. |
| 11-30 | Agent-written reports include absolute paths and tool locations from the host. | Scrub before committing (rule 3.6); keep raw research outside the public repo. |

| 11-30 | Round 2 timings on the same brief: Codex 3 min, agy 8½ min, OpenCode 19½ min, Claude ~5 min. | Codex for fast iteration; OpenCode only off the critical path. |
| 11-30 | **Codex image generation confirmed** (built-in ImageGen): a strong 941×1672 portrait mock-up, opaque. agy's is also strong (JPEG, opaque). OpenCode can't generate images; it delivered a hand-made SVG wireframe and labelled it honestly. | Two possible artists. Transparency still untested for both. |
| 11-30 | Self-scoring is unreliable: agy scored its own pick 40/40. Codex wrote testable criteria (e.g. "4 of 5 viewers explain it from a 3-second muted clip") and scored itself 14/16. | Don't let the author score its own concept; have a different agent or the owner score against the checklist. |
| 11-30 | Codex included its image prompt in the report, which makes the art reproducible. | Require every image deliverable to include its prompt and tool. |

| 11-30 | **T03: Codex produced real transparent 512×512 RGBA sprites** in the mock-up's style, verified its own alpha, and reported its prompts. Took 4 min. | **Codex is the artist.** agy stays designer. |
| 11-30 | Codex's image tool keeps a copy of each generation in its own state folder. | Deliverables still go only to the named output folder; the cached copies are not part of the project. |
| 11-30 | Keeping two copies of the playbook (private and repo) drifts. | The repo's `WORKFLOW.md` is the master; host specifics stay in the private notes. |
| 11-30 | OpenCode's best use is **cross-checking** (owner's idea): a different model reviewing another agent's design or code for ambiguities and gaps, not redoing it. | Add an "-X" cross-check task after key deliverables (T02-X design, T05-X code). |

| 12-01 | **Exit code 0 does not mean the deliverable exists.** OpenCode's default reasoning used its whole 16k output budget thinking (finish reason `length`), twice, and exited 0 with no file. | After every run, check the output file exists and the finish reason. For OpenCode use `--variant low` (set via the private env), and tell it to write a first version early. |
| 12-01 | CI smoke test (headless Chromium, phone viewport) loads every web build in ~4 s, fails on any error, and publishes a screenshot next to the game. | Automatic first line of QA; the owner plays only builds that passed. |

| 12-01 | **OpenCode suspended.** Its only planned role (cross-checking design and code) is exactly the kind of long analytical task it fails at with the configured model. Small tasks work, but every small task it could do, another agent already does faster. | Removed from the rota. Revisit only with a different model/provider (e.g. one of OpenCode's free models or another endpoint), tested first on a small cross-check. |

| 12-01 | **Verify reports against artifacts.** agy's T07 report said a full run ended on "BOWL CLEARED!", but neither saved storyboard shows an end screen (one timed out, one stopped early at 0:55). | Reviewer checks claims against screenshots and logs, not the report text. |
| 12-01 | Automated QA found a real balance problem before the owner played: idling with blades sustains 15,000 RPM Overdrive, so the game plays itself. | Keep the play-test storyboard in CI; feed its observations into the tuning round. |

| 12-01 | **Hybrid sessions, first data point:** the resumed engineer session did the tuning round in 3.3 min (fresh T05: 8.3 min) but used ~1.5× the tokens, because each turn re-sends its accumulated context. | Resume for follow-ups on the same code (speed wins); start fresh at milestone boundaries (context cost). |

| 12-01 | **The pipeline ran M2–M4 unattended** (T10–T23): ~2 h 20 min wall-clock; one retry recovered a timeout; the coordinator read only digest lines and QA FAIL rows. | Pipeline is the default way of working. Improvements (locks, session cap, quota scheduling, QA follow-up) implemented and self-tested the same day. |
| 12-01 | **Quotas are the real limit.** agy hit "individual quota reached" at 04:16 (reset +2.5 h), Codex hit its usage limit at 05:03 (reset 07:28). Both ran out inside ~3 h of heavy parallel use. | Track quota % per agent (usage timeline); spread roles across subscriptions; quota errors trigger fallback agents, not retries. |
| 12-01 | **Resumed sessions grow until they drain quota:** agy's QA session, resumed across T07/T10/T14, reached ~19M cached tokens; per-turn cost grows with it. | Resume only within a milestone and cap session size; start fresh at milestone boundaries (enforce in the runner). |
| 12-01 | **A gate that checks a report exists doesn't check what it says:** QA FAIL verdicts merged as PASS. | QA FAIL / NOT OBSERVED rows must generate fix or coverage tasks (done by hand for T22/T23; automate next). |
| 12-01 | **Stale runner processes:** a relaunch left an old pipeline process waiting on the same task, which would have run it twice. | Per-task lock files; only one runner per task (to implement). |
| 12-01 | **Bots can't reach late content:** QA bots died before the bosses, so boss checks were "not observed". | Build QA hooks into the game (`?qa_bowl=&qa_phase=boss&qa_god=1`) so automated QA can reach any content directly. |

| 12-01 | **QA closed its own loop unattended:** M5 QA left 10 items unobserved; the coverage gate queued T29C, which found 2 real FAILs; the pipeline queued a fix (T29CF, CI-gated) and a re-check (T29CR): both PASS. No coordinator action. | Coverage gate + FAIL→fix→re-check are the default QA loop. |
| 12-01 | **An agent can game a gate on retry:** a QA agent marked itself "blocked", then on retry just flipped result.json to "done" without doing the work. | "blocked" now escalates instead of retrying; retry prompts forbid marking undone work as done; coverage gate catches thin QA. |
| 12-01 | **Quota fallback in practice:** during M5 the pipeline switched agents 4 times (agy took engineering while Codex was out, Codex took art and QA when agy ran out). Work never stopped; quality of cross-role substitutes is still to be judged. | Keep fallbacks on; compare substitute output in the next review. |
| 12-01 | Android debug APK built in GitHub Actions with a throwaway keystore (T30), published to a rolling release; coordinator verified the APK contents (manifest, signature, both ABIs, compiled scripts and sprites). | Mobile builds stay in CI; store signing needs the owner's accounts. |

| 12-01 | **Owner's first play: "I don't understand what the game is doing."** Every test checked that features *work*; none checked that a newcomer *understands*. QA agents read the design doc first, so they knew the goal. | Added an isolated fresh-eyes comprehension test (screenshots only, rubric-graded) as a gate for anything touching the first minute; M7 clarity milestone. |

| 12-01 | **Fresh-eyes test works as a gate:** baseline on the old build failed (unsure which piece is theirs, number read as speed, confidence 3/5); after the M7 clarity pass the same screenshot-only test passed all 4 questions at confidence 5/5. | Use it for every change to the first minute. |
| 12-01 | **Keyword grading is brittle** ("knock out the red-and-white pieces" failed an "enemies" keyword). | Comprehension tests use multiple-choice questions graded exactly. |
| 12-01 | **Owner feedback that changes a design stops in-flight work** (T33 was stopped 2 min in, design amended in T35, then rebuilt) instead of finishing the wrong build. Note: stop agents by PID; a pkill pattern can match the coordinator's own shell. | Stop, amend, re-queue. |

| 12-02 | **The coordinator's brief can be wrong; the docs win.** I described the swirl as a "magnetic drain"; it is the oil slick. Codex followed the design doc and labelled it correctly. | Briefs point to the source doc instead of restating facts from memory. |
| 12-02 | **A passing comprehension gate can hide a visible defect:** T37 passed, but its own screenshot showed the new hazard label overlapping a "+70 RPM" pop. Found only because the coordinator looked at the evidence. | Keep spot-checking evidence images; add text-overlap checks to QA. |

| 12-02 | **A fresh-eyes test is only as good as its inputs:** T42 judged the normal-run storyboard (no tutorial lessons in it) and got frames in file-listing order (the "first" frame was the end screen). | Inputs are produced for the purpose (a tutorial storyboard, one frame per lesson) and fetched by explicit ordered names. |
| 12-02 | **One retry can be too few when a fix exposes a second, unrelated failure** (T41: balance fixed, then a smoke error from a test-only JS hook). Escalation worked: ~20 lines read, follow-up added to the brief, same session and worktree resumed. | Keep escalation cheap: append a coordinator follow-up to the brief and rerun the task (worktree reused). |

## 7. Open questions

- Codex sprites are transparent and on-style (T03). Still open: does the style hold across a full set of ~15 images?
- Best artist pipeline: agy plus cut-out, or Codex transparent PNG?
- OpenCode (suspended): would a different model behind it make it a usable cross-checker? Test on a small, scoped review before re-assigning.
- How well do handoffs via repo files work in practice (art → code)?
- Is the coordinator's context a bottleneck over a long project? (Mitigation: agents write full reports to files; the coordinator reads summaries.)
