# Smithers workflow layer (vendored, draft)

Durable [Smithers](https://smithers.sh) equivalents of the `rig-task`/`rig-epic`
skills, vendored from `agent-rig/rig`'s `feature/smithers` branch
([rig#28](https://github.com/agent-rig/rig/pull/28), unmerged/draft upstream).
This is rig's **second execution surface**: `.claude/skills/**` is prose an
interactive agent *follows*; these `.tsx` files are graphs a Smithers run
*executes*. Same steps, enforced instead of instructed.

## What's here

| File | Role |
|---|---|
| `workflows/rig-epic.tsx` | Durable integration-branch epic: preflight → plan → front-loaded Arch/QA spec → spec gate → per-child `rig-task` fan-out → combined-diff review → finish. |
| `workflows/rig-task.tsx` | Durable single unit of work: preflight → setup → spec review → RED → GREEN loop → refactor → review-find/fix loop → PR → review-bot. |
| `ui/rig-epic.tsx`, `ui/rig-task.tsx` | `<UI>` dashboards (`smithers ui <runId>`) — the durable-run analog of `/inspect`. |
| `agents.example.ts` | **Reference only**, machine-generated. Not used directly — see Setup below. |

## Status in this repo

Not wired up yet. `/dispatch` and `/inspect` (`.claude/skills/dispatch`,
`.claude/skills/inspect`, `.claude/scripts/{dispatch,inspect,set-status}.sh`)
remain the live autonomous-execution path — a bash polling loop against the
GitHub Project board — until this layer replaces them.

**`rig-crank.tsx` (pending).** The actual board-operation workflow — the
durable equivalent of `dispatch.sh`'s reconcile-and-launch loop — doesn't
exist yet. It's being developed upstream in `agent-rig/rig` as a new
workflow. Once it lands: vendor it here alongside `rig-task.tsx`/`rig-epic.tsx`,
point it at this repo's GitHub Project (`.rig/config.json` + the board
conventions in `.claude/WORKFLOW.md`), and retire `dispatch.sh`/`inspect.sh`/
`set-status.sh` and their skills in favor of `smithers ui <runId>`.

## Setup (when adopting this layer)

These workflows assume a project that's run `smithers init`:

1. `bunx smithers-orchestrator init` — creates `.smithers/` (`bunfig.toml`,
   `preload.ts`, `smithers.config.ts` with `repoCommands`).
2. `smithers agents add` — generates a machine-specific `.smithers/agents.ts`
   exporting `providers` with, at minimum, the pools this repo's role maps
   reference: `claude` (used by the epic's `--advisor` gate), `claudeOpus`
   (architect/reviewer), `claudeSonnet` (qa/coder). **Do not** hand-write or
   commit `agents.ts` — it's per-environment; `agents.example.ts` above shows
   the pool names/model wiring the workflows expect, for reference only.
3. Confirm `smithers.config.ts`'s `repoCommands` match `AGENTS.md`'s four
   commands (`cargo build`/`cargo test`/`cargo clippy --all-targets -- -D
   warnings`/`cargo fmt --all --check`).
4. `rig-epic.tsx` loads `rig-task.tsx` by relative path and reads
   `.rig/config.json` + `.rig/epics/*.json` — both already exist in this repo
   (see the migration that added this file).

## Parity contract

Skill prose (`.claude/skills/rig-task`, `.claude/skills/rig-epic`) and these
graphs must not drift: a behavior change to one needs a matching change in
the other. Where a step is a real enforceable gate, the graph is the source
of truth and the prose mirrors it as guidance.
