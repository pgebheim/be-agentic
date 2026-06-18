export const meta = {
  name: 'dispatch-drain',
  description: 'Drain the board’s ready Todo cards in one supervised run (reconcile, then loop-until-dry over worktree-isolated implementer agents).',
  whenToUse:
    'When you want to work the whole ready set right now and watch it finish, rather than leaving the always-on `/dispatch` poll loop running. One bounded run — not a substitute for the standing queue.',
  phases: [
    { title: 'Reconcile', detail: 'read board/issue/PR truth via dispatch.sh --plan-json; compute ready set' },
    { title: 'Drain', detail: 'one implementer agent per ready card, worktree-isolated, looping until the queue is dry' },
  ],
}

// ---- args ----------------------------------------------------------------
// args.dryRun  : boolean  — compute + report the plan, launch nothing (mirrors `dispatch.sh --dry-run`)
// args.max     : number   — max implementers per round (default 2, matches DISPATCH_MAX)
// args.only    : number[] — restrict dispatch to these issue numbers (others are left ready)
// args.repoDir : string   — absolute path to the checkout to operate in. Workflow subagents
//                           run from the main checkout by default; set this to target another
//                           checkout/worktree (e.g. before these changes are merged to main).
// `args` may arrive as a parsed object or as a JSON-encoded string depending on
// how the run was launched — normalize to an object before reading fields.
const A = typeof args === 'string' ? (() => { try { return JSON.parse(args) } catch { return {} } })() : (args || {})
const dryRun = !!A.dryRun
const max = Number(A.max) || 2
const only = Array.isArray(A.only) ? A.only.map(Number) : null
const repoDir = A.repoDir || null
const cd = repoDir ? `cd ${repoDir} && ` : ''

// The plan emitted by `.claude/scripts/dispatch.sh --plan-json` (read-only).
const PLAN_SCHEMA = {
  type: 'object',
  additionalProperties: true,
  properties: {
    running: { type: 'number' },
    cap: { type: 'number' },
    reconcile: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: true,
        properties: { num: { type: 'number' }, from: { type: 'string' }, to: { type: 'string' } },
        required: ['num', 'from', 'to'],
      },
    },
    ready: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: true,
        properties: { num: { type: 'number' }, itemid: { type: 'string' }, epic: { type: 'boolean' } },
        required: ['num', 'itemid', 'epic'],
      },
    },
    holds: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: true,
        properties: { num: { type: 'number' }, deps: { type: 'string' } },
      },
    },
    error: { type: 'string' },
  },
  required: [],
}

// Run the read-only planner and return its structured JSON. Mutates nothing.
async function computePlan() {
  return await agent(
    [
      'Run this exact command and return ONLY the JSON it prints on stdout as your structured output:',
      '',
      `    ${cd}.claude/scripts/dispatch.sh --plan-json`,
      '',
      'The command is read-only — it reconciles nothing and launches nothing. It prints exactly one JSON object on stdout (human-readable notes go to stderr; ignore them).',
      'Do not modify any files, branches, issues, or the board. If the command exits non-zero, return an object with an "error" field set to the stderr text and empty "ready"/"reconcile" arrays.',
    ].join('\n'),
    { label: 'reconcile', phase: 'Reconcile', schema: PLAN_SCHEMA },
  )
}

// Launch one implementer for a ready card, isolated in its own git worktree so
// concurrent implementers never collide on the working tree. Mirrors the prompts
// the shell dispatcher hands to headless `claude`.
async function implement(card) {
  const prompt = card.epic
    ? `Run /epic start ${card.num} if it has no integration branch yet, then /epic run ${card.num}. Implement and merge each child into the integration branch. Do NOT run /epic finish — a human reviews the squash-to-main. Report the integration branch and per-child outcomes.`
    : `/implement ${card.num}`
  const label = card.epic ? `epic #${card.num}` : `ticket #${card.num}`
  const out = await agent(prompt, { label, phase: 'Drain', isolation: 'worktree' })
  return { num: card.num, epic: card.epic, report: out }
}

// ---- run -----------------------------------------------------------------
phase('Reconcile')
const plan = await computePlan()

if (!plan || plan.error || !Array.isArray(plan.ready)) {
  log(`Could not compute a plan${plan && plan.error ? `: ${plan.error}` : ''}.`)
  return { ok: false, reason: 'no-plan', plan }
}

const select = (cards) => (only ? cards.filter((c) => only.includes(c.num)) : cards)
log(
  `reconcile: ${plan.reconcile?.length || 0} status fix(es) · ready: ${plan.ready.length} · holds: ${plan.holds?.length || 0} · running: ${plan.running}/${plan.cap}`,
)

if (dryRun) {
  // No mutation, no launch — the diff-against-dispatch.sh preview path.
  return {
    mode: 'dry-run',
    wouldReconcile: plan.reconcile || [],
    wouldDispatch: select(plan.ready),
    holds: plan.holds || [],
    running: plan.running,
    cap: plan.cap,
  }
}

// Live: apply the board reconciliation first (closed→Done, PR→In Review, …).
// Running dispatch.sh with no flag and DISPATCH_PERMS unset reconciles the board
// but launches nothing — idempotent housekeeping before we drain.
if (plan.reconcile && plan.reconcile.length) {
  await agent(
    `Run \`${cd}.claude/scripts/dispatch.sh\` (no flags) with the DISPATCH_PERMS environment variable UNSET. This applies board status reconciliation and launches nothing (launching requires DISPATCH_PERMS, which must stay unset here). Report the reconcile lines it printed.`,
    { label: 'apply-reconcile', phase: 'Reconcile' },
  )
}

// Drain: loop-until-dry. Each round grabs up to `max` ready cards that this run
// hasn’t already dispatched, runs them concurrently, then recomputes the plan —
// so cards whose `Depends on:` issues just closed become ready and get picked up
// in a later round. Tracking dispatched numbers in-process is required because
// in-run agents (unlike the shell dispatcher’s nohup’d processes) create no lock
// files, so the planner can’t see them as live until /implement moves the card.
phase('Drain')
const dispatched = new Set()
const results = []
let round = 0
let current = plan

while (true) {
  let ready = select(current.ready || []).filter((c) => !dispatched.has(c.num))
  if (!ready.length) break

  const batch = ready.slice(0, max)
  if (ready.length > batch.length) {
    log(`round ${round + 1}: ${ready.length} ready, taking ${batch.length} (cap ${max}); rest follow as slots free`)
  } else {
    log(`round ${round + 1}: dispatching ${batch.length} card(s): ${batch.map((c) => '#' + c.num).join(', ')}`)
  }
  batch.forEach((c) => dispatched.add(c.num))

  const outcomes = await parallel(batch.map((c) => () => implement(c)))
  results.push(...outcomes.filter(Boolean))
  round += 1

  // Recompute against fresh ground truth: deps unblocked, PRs opened, issues closed.
  current = await computePlan()
  if (!current || !Array.isArray(current.ready)) break
}

const stillHeld = (current && current.holds) || []
log(`drain complete: ${results.length} implementer(s) over ${round} round(s); ${stillHeld.length} card(s) still held on deps`)

return {
  mode: 'live',
  dispatched: [...dispatched],
  rounds: round,
  results,
  stillHeld,
}
