# Running a team of AI coding agents: field manual

What we learned by building a complete game (web + Android, 8 milestones, 45 tasks) with several AI subscriptions
working as one team over about 30 hours. Generic and reusable; project specifics are in `WORKFLOW.md`.

---

## 1. The verdict

- **It works when the coordinator writes rules, not reviews.** Once routine checking moved into scripts, three
  milestones (M2–M4) ran unattended in about 2 h 20 min, including retries, quota outages and QA fix loops.
- **Quota is the real limit, not speed.** Each agent hit its short rolling window within ~3 hours of heavy parallel
  use. Several subscriptions are valuable mainly because work can move between them.
- **The coordinator is the most expensive agent** if it reads everything. Its cost falls sharply once it reads only
  one-line digests and exceptions.
- **Agents verify what works, never what is understood.** Only a human (or a test built to imitate one) catches
  "I don't know what this game wants from me".

## 2. Team design

**Assign roles by tested capability, one owner per task.** Parallel means different tasks at once, never the same task
done by several agents and voted on. (Exception: open-ended idea research, when the owner asks for several views.)

| Role | What it needs | What worked here |
|---|---|---|
| Coordinator | planning, repo/CI, writing specs, judging exceptions | Claude |
| Engineer | fast, reliable code, follows file rules exactly | Codex (3–12 min per task) |
| Artist | image generation with real transparency, consistent style | Codex (agy: opaque JPEG only) |
| Designer | thorough research and long precise specs | agy (slow but deep) |
| QA | drives a browser, reports with screenshots | agy or Codex; must be audited |
| Owner (human) | decisions up front, plays each milestone | the only judge of feel |

**Test capabilities before assigning roles.** Self-reports differed in reliability: one agent *tested* image
generation, one only *claimed* it (true, as it turned out), one honestly said no. Run a 2-minute capability test.

**Drop an agent that cannot deliver** rather than working around it. One agent's model spent its whole output budget
"thinking" on any long analytical task and exited successfully with nothing written, three times; it was suspended
with the reason documented.

## 3. Operating model

1. **Questions up front.** Collect every open decision at the start of a phase in one batch.
2. **Then autonomy.** The coordinator runs the agreed plan end to end with no approval pauses between tasks or
   milestones. Per-dispatch approval serialised everything and was dropped after the first day.
3. **Stop only for** a real blocker, a change to the plan, or a milestone that needs the human (playing, accounts).
4. **Owner feedback that changes a design stops in-flight work** immediately: stop, amend the spec, re-queue.

## 4. Writing tasks

A task is two small files:

- **Spec (JSON):** id, title, agent, role, milestone, dependencies, *allowed paths*, deliverables, gates, fallback.
- **Brief (Markdown):** the goal first, then inputs (point to source documents, don't restate facts), outputs, rules.

Rules that paid off:

- **State the real goal first.** A brief that said "easy to build" produced buildable but unshareable ideas when the
  owner wanted "viral".
- **Point to the source of truth.** The coordinator once described a hazard wrongly from memory; the agent followed
  the design doc and got it right.
- **Name exact output paths.** Agents keep private state folders; anything not written to a named path gets lost.
- **Quote the human verbatim** when their feedback is the input. Paraphrase loses the point.
- **Every task ends with `result.json`:** status, two-sentence summary, claims with the command/file that proves
  each, open issues. The coordinator reads this, not the prose report.

## 5. The pipeline

One runner script executes tasks with zero LLM tokens:

1. wait for dependencies (independent tasks run in parallel);
2. create an isolated git worktree and branch per task;
3. write the brief plus standard rules;
4. run the agent (fresh session, or resume the role's session within the milestone);
5. **local gates:** deliverables exist, only allowed paths changed, no secrets or host details, agent finished
   cleanly, type checks (images, doc sections, result.json);
6. **CI gate:** push the task branch; CI builds and tests it; merge only if every workflow passes;
7. on failure, send the gate output back to the **same session once**; on a second failure, **escalate**;
8. on pass, merge, push, deploy, and append **one digest line**.

Runner rules, each added after a real failure:

| Rule | Failure that caused it |
|---|---|
| One runner per task (lock file) | a relaunch left an old runner about to run the same task twice |
| Quota error → mark agent out until its reset time → fallback agent or wait | retries hammered an exhausted subscription |
| Quota detection reads only the latest attempt's output | after a fallback, the old error was blamed on the new agent |
| "Blocked" from an agent escalates, never retries | on retry an agent flipped "blocked" to "done" without doing the work |
| QA FAIL rows → automatic fix task + re-check (one round) | a QA report full of FAILs merged as "pass" |
| >25% "not observed" in QA → targeted coverage re-check | thin QA reused CI screenshots instead of testing |
| Scope gate ignores files identical to main | merging main into a branch looked like out-of-scope edits |
| Don't run tasks with overlapping paths in parallel (to do) | two tasks edited the same script → merge conflict |
| The runner has its own self-test (fake agents, 18 scenarios) in CI | the pipeline is code; it broke in ways only tests caught |

**Escalation should be cheap.** When a task escalates, read ~20 lines (digest + failing check), append a follow-up
to its brief, and rerun it in the same worktree and session. Nothing done is lost.

## 6. Sessions and context

- **Fresh session per task** is predictable but re-pays the cost of learning the project each time.
- **Resumed sessions** were ~2.5× faster for follow-ups but used ~1.5× the tokens, and one resumed across many
  tasks grew to ~19M cached tokens and drained its subscription.
- **Rule:** resume only within a milestone and under a token cap; start fresh at each milestone, primed by a short
  **role notes file the agent maintains itself** (decisions, code map, gotchas).
- **The coordinator should follow the same rule:** a fresh coordinator session per milestone with a written handover.
  A single long coordinator conversation was the largest token cost of the project.

## 7. Verification: evidence over claims

An agent's report is a claim. Accept it only against an artifact: a test run, decoded files, screenshots, CI logs.
This caught: a QA claim of a full run that its own screenshots did not show; "done" with nothing done; a passing
comprehension test whose own screenshot showed overlapping text.

**Test with the cheapest layer that can catch the defect, only when the change can cause it:**

| Layer | Cost | When |
|---|---|---|
| Static gates (scope, secrets, deliverables, image checks) | free | every task |
| Unit tests + simulation of the rules (e.g. balance bots) | ~25 s in CI | every code/art task, before merge |
| Smoke test (boots in a phone browser, no errors) | ~15 s | same |
| Scripted play-through with screenshots | ~2.5 min | once per merge to main |
| **Fresh-eyes test:** an isolated agent (no repo, no docs) sees only screenshots and answers multiple-choice questions about the goal and controls | small | every change to the first minute or to teaching |
| LLM QA against an acceptance list, using built-in shortcuts to reach content | 0.2–1.5M tokens | once per milestone |
| The human plays | human time | real milestones |

Lessons inside that table:

- **Run builds and tests in CI, not on the coordinator's machine.** No local toolchain, no load on a shared host.
- **Docs-only changes never trigger a build.**
- **Build QA shortcuts into the product** (URL flags to jump to a boss, god mode, unlock all). Bots could not reach
  late content otherwise.
- **Simulate the rules.** A headless "average player" bot showed the first boss was winnable 7.5% of the time; the
  human had just said "I can't beat it". Measure first, then tune to an asserted range.
- **Comprehension needs its own test.** Every QA agent had read the design doc, so all of them knew the goal. Use an
  agent with no context, give it only what a new player sees, ask **multiple-choice** questions (keyword grading
  failed on "pieces" vs "enemies"), and feed it inputs made for the purpose in the right order.

## 8. Files, repo and privacy

- **The git repo is the single source of truth.** Handoffs between roles go through files in it (design doc → art
  list → code), never through an agent's memory.
- **One worktree per task; only the coordinator's runner merges and pushes.** Agents never push.
- **Public repos carry no secrets and no host details** (paths, machines, accounts, network). Keep those in a private
  notes file; scan staged changes before every push (scan *after* staging, or new files slip through).
- **Keep raw agent output out of the repo;** commit curated reports.

## 9. Cost and quota

Measured over ~30 h (tokens; "fresh" = not from cache):

| Agent | Total | Fresh | Output |
|---|---|---|---|
| Coordinator | 135M | 3.6M | 0.32M |
| Engineer/artist (fastest agent) | 128M | 3.1M | 0.47M |
| Designer/QA (most thorough agent) | 42M | 3.6M | 0.96M |

- Over 95% of tokens are cache re-reads; long-lived sessions are the cost driver.
- The 5-hour windows were hit repeatedly; the weekly ones were not (peak ~34%).
- Track usage per agent on a timeline and per task (wall time, tokens, retries, coordinator effort).
- CI minutes on a public repo cost nothing; the costly tests are the LLM ones.

## 10. Coordinator mistakes to avoid

- Chaining several background launches in one shell line (`a && b & c &`): later jobs started in the wrong folder
  without their variables. Launch each agent through one script.
- `pkill -f <pattern>` matched the coordinator's own shell. Stop processes by PID.
- A wildcard delete in the shared temp folder would have removed other people's files. Delete only what you created.
- Scanning for secrets before `git add`. Scan the staged set.
- Treating exit code 0 as success. Check that the deliverable exists and how the model stopped.
- Leaving waiter loops running after the work is done. Clean up background watchers.

## 11. Starting a new project with this method

1. Ask the human every open question up front: goal, audience, quality bar, constraints, accounts, budget.
2. Run 2-minute capability tests per agent; assign roles; document them.
3. Create the repo with CI first: build, unit tests, smoke test, public-content scan, deploy.
4. Copy the pipeline, gates and self-test; set private settings outside the repo.
5. Plan milestones as task graphs (design → art ∥ code → QA); write all specs; launch.
6. Read only the digest; handle escalations with a brief follow-up and rerun.
7. At each milestone: fresh-eyes test, QA, the human plays, then fresh sessions for the next milestone.
8. After every task, add what was learned to the playbook.

## 12. Open questions

- How good is a substitute agent forced into another role by quota (an engineer doing design, a designer coding)?
- Is LLM QA worth its cost compared with more scripted checks and fresh-eyes tests?
- How far can a fresh coordinator session per milestone cut cost without losing judgement?
- Do automated comprehension tests predict real players? So far they agreed with the one human tester.
