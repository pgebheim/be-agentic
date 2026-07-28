---
name: spec
description: "Define or refine the project spec / goal that everything else decomposes from. Writes specs/prd.md — the product context the architect, sprint, and epic skills read. Triggers on: 'spec', 'project spec', 'write the spec', 'project goal', 'prd', 'define the project', 'what are we building'."
argument-hint: "[<one-line project goal or feature theme>] | refine | status"
allowed-tools: [Bash, Read, Write, Edit]
---

# Project Spec

Produce and maintain `specs/prd.md` — the single product-context document
that `architect`, `/rig-sprint plan`, and `/rig-epic plan` all read before
decomposing work. A good spec is what makes the downstream tickets
coherent instead of a pile of disconnected tasks.

## Arguments

`$ARGUMENTS` is an optional one-line goal/theme, or `refine`, or `status`.

## `status` (or no args, when a spec already exists)

Read `specs/prd.md` and report: the stated goal, the feature list and
which features map to existing epics/issues (`gh issue list --label epic`),
and what's not yet decomposed. Recommend the next step (`/rig-epic plan` or
`/rig-sprint plan` for an undecomposed feature). Don't modify anything.

## Writing the spec (a goal was given, or no spec exists yet)

1. **Gather context.** Read `AGENTS.md` (stack, architecture,
   constraints), `README.md`, and any reference material the user
   pointed at. Explore the existing codebase so the spec reflects what's
   already there, not a greenfield fantasy.
2. **Draft `specs/prd.md`** with these sections:

   - **Goal** — one paragraph: what we're building and why it's worth
     building. Concrete and falsifiable, not aspirational mush.
   - **Non-goals** — what we're explicitly NOT doing, so scope doesn't
     creep. This is half the value of the doc.
   - **Users / consumers** — who or what uses this (humans, other
     services, the explorer UI, validators…).
   - **Success criteria** — the handful of observable conditions that
     mean "done." Each should be demonstrable.
   - **Features** — the decomposable units of work, each a few lines:
     name, what it delivers, and a first-cut **shape tag**:
     - `[epic]` — children interleave; one's runtime contract depends on
       another being partially built (use `/rig-epic plan`).
     - `[sprint]` — independent; each lands on the default branch on its
       own (use `/rig-sprint plan`).
     This tag is a hint, not a contract — `/rig-epic plan` and
     `/rig-sprint plan` re-check shape before committing.
   - **Open questions / risks** — what's uncertain, what could blow up.
   - **Milestones** (optional) — a suggested order to build the features.

3. **Keep it tight.** A PRD that nobody reads is worthless. Aim for one
   screen of substance. Link to `AGENTS.md` for stack detail rather than
   repeating it.

4. **Write the file** to `specs/prd.md` (create `specs/` if needed).
   Commit it if the user is working on a branch and asks; otherwise leave
   it staged for them to review.

5. **Hand off.** End with a short table of the features and their shape
   tags, and the suggested entry point:

   | Feature | Shape | Next step |
   |---|---|---|
   | … | epic / sprint | `/rig-epic plan "<feature>"` |

   Tell the user: pick a feature and run `/rig-epic plan` or `/rig-sprint
   plan` to turn it into GitHub issues. Don't auto-create issues from here
   — the spec is the plan; decomposition is a deliberate next step.

## `refine`

Read the current `specs/prd.md`, take the user's adjustments, and update
it in place. Preserve the section structure. Note what changed.
