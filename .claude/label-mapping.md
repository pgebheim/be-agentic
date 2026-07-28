# Label mapping

Single source of truth mapping ticket/PR *type* and *shape* to GitHub labels.
`rig-issue` and `rig-task` read this (via `tracker.labelMapFile` in
`.rig/config.json`); if it's absent they skip label logic. Keep in sync with
whatever a human applies by hand — there's no CI labeler workflow in this repo.

## By conventional-commit type (from the PR/ticket title)

| Title prefix | Label |
|---|---|
| `feat:` | `feature` |
| `fix:` | `bug` |
| `chore:` / `refactor:` / `test:` / `docs:` / `perf:` | `chore` |

## By work shape (applied by `/rig-epic`, `/rig-sprint` at creation time)

| Shape | Label |
|---|---|
| Epic parent (interleaved multi-ticket arc, integration branch) | `epic` |
| Sprint ticket (independent, lands on `main` on its own) | `sprint` |

`/dispatch` only picks up **Todo**-column cards labeled `epic` or `sprint` —
apply the right one by hand right after `/rig-epic plan` or `/rig-sprint plan`
if the skill doesn't (`gh issue edit <n> --add-label epic|sprint`) until that's
automated upstream.

## By priority

| Label | Meaning |
|---|---|
| `p1` | urgent |
| `p2` | high |
| `p3` | normal (default if unset) |
| `p4` | low |

## Other repo labels

| Label | Meaning |
|---|---|
| `in-progress` | set by `/dispatch` when it launches a headless implementer |

> Delete rows you don't use and add your own. The point is that labels are
> applied deterministically from title/shape/paths, not hand-picked per PR.
