# Smithers workflow layer (vendored, draft)

Durable [Smithers](https://smithers.sh) equivalents of the `rig-task`/`rig-epic`
skills, vendored from `agent-rig/rig`'s `feature/smithers` branch
([rig#28](https://github.com/agent-rig/rig/pull/28), unmerged/draft upstream),
matching `install.sh --smithers`'s vendoring convention (hidden `.smithers/`,
`RIG-WORKFLOWS.md` naming). This is rig's **second execution surface**:
`.claude/skills/**` is prose an interactive agent *follows*; these `.tsx`
files are graphs a Smithers run *executes*. Same steps, enforced instead of
instructed.

## What's here

| File | Role |
|---|---|
| `workflows/flows/task-flow.tsx` | **`TaskFlow`** — the one-unit graph (preflight → setup → spec review → RED → GREEN loop → refactor → review-find/fix loop → PR → review-bot) as a composable fragment, no `<Subflow>`. |
| `workflows/flows/epic-flow.tsx` | **`EpicFlow`** — the integration-branch epic graph as a fragment: preflight → plan → front-loaded Arch/QA spec → spec gate → per-child inline `TaskFlow` lanes → combined-diff review → finish. |
| `workflows/rig-task.tsx` | Thin `<Workflow>` wrapper over `TaskFlow` — the standalone `/rig-task`. |
| `workflows/rig-epic.tsx` | Thin `<Workflow>` wrapper over `EpicFlow` — the standalone `/rig-epic`. |
| `workflows/rig-loop.tsx` | **Autonomous build loop** (no skill counterpart, marked upstream as a first-pass **SKETCH**): advisor-picks the next ready ticket from a scope, classifies epic-vs-task, composes `EpicFlow`/`TaskFlow` inline, verifies with an evidence-based risk-probe gate, lands, and loops until the backlog is dry or the budget's spent. **This is the closest thing to a `/dispatch` replacement — see the gap below before treating it as one.** |
| `workflows/rig-delegation-spike.tsx` | Spike/evaluation only — points Smithers' off-the-shelf `DelegationChain` at one ask, for comparison. Not canonical. |
| `ui/rig-epic.tsx`, `ui/rig-task.tsx` | `<UI>` dashboards (`smithers ui <runId>`) — the durable-run analog of `/inspect`. |
| `agents.example.ts` | **Reference only**, machine-generated. Not used directly — see Setup below. |

## Status in this repo: not wired up

`/dispatch` and `/inspect` (`.claude/skills/dispatch`, `.claude/skills/inspect`,
`.claude/scripts/{dispatch,inspect,set-status}.sh`) remain the live
autonomous-execution path — a bash polling loop against the GitHub Project
board — until this layer replaces them. Nothing here has been run yet: `bun`
and the `smithers` CLI aren't installed on this machine, and running it for
real (especially `rig-loop`'s `land` step, which squash-merges to trunk)
would be a live action against `pgebheim/be-agentic`, not a dry run.

**Gap vs. `/dispatch`'s model.** `rig-loop`'s `pick` step queries "the
tracker" directly via an advisor prompt (ready = `blockedBy` all Done) — it
does **not** poll this repo's GitHub Project **Todo column** the way
`/dispatch` does. That column is this repo's human "go" gate (park in
Backlog, promote to Todo to hand off); `rig-loop` as shipped would instead
drain *everything* ready in scope, with no such gate unless the `scope` input
is used to fence it off (e.g. a label/milestone query). Adopting `rig-loop`
as `/dispatch`'s replacement means either accepting that behavior change or
scoping every invocation — not a drop-in swap.

## Setup (when actually adopting this layer)

These workflows assume a project that's run `smithers init`:

1. Install `bun` (not present on this machine yet).
2. `bunx smithers-orchestrator init` — creates the surrounding `.smithers/`
   package (`bunfig.toml`, `preload.ts`, `smithers.config.ts` with
   `repoCommands`) alongside the workflow files vendored here.
3. `smithers agents add` — generates a machine-specific `.smithers/agents.ts`
   exporting `providers` with, at minimum, the pools this repo's role maps
   reference: `claude` (used by `rig-epic`'s `--advisor` gate and `rig-loop`'s
   picker), `claudeOpus` (architect/reviewer/pick/verify), `claudeSonnet`
   (qa/coder/land). **Do not** hand-write or commit `agents.ts` — it's
   per-environment; `agents.example.ts` shows the pool names/model wiring
   the workflows expect, for reference only.
4. Confirm `smithers.config.ts`'s `repoCommands` match `AGENTS.md`'s four
   commands (`cargo build`/`cargo test`/`cargo clippy --all-targets -- -D
   warnings`/`cargo fmt --all --check`).
5. `rig-epic.tsx`/`rig-loop.tsx` load `rig-task` by relative path and read
   `.rig/config.json` + `.rig/epics/*.json` — both already exist in this repo.

## Parity contract

Skill prose (`.claude/skills/rig-task`, `.claude/skills/rig-epic`) and these
graphs must not drift: a behavior change to one needs a matching change in
the other. Where a step is a real enforceable gate, the graph is the source
of truth and the prose mirrors it as guidance.
