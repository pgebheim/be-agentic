# be-agentic

A minimal BFT blockchain + block explorer built on the [commonware](https://commonware.xyz) library suite — used as a demo of a portable multi-agent development workflow (`.claude/` skills driving GitHub Issues + PRs).

## Try the workflow yourself (clone-and-follow-along)

This repo doubles as a hands-on tutorial for working *agentically* — running big
tasks in the background while you plan and review in the foreground. Follow the
companion walkthrough in **[TUTORIAL.md](TUTORIAL.md)** (and the video series).

**Prerequisites**

- [`gh`](https://cli.github.com/) (GitHub CLI) **≥ 2.20**, authenticated:
  `gh auth login`
- gh token scopes **`repo`** and **`project`**. Add them if missing:
  `gh auth refresh -s project,read:project,repo`
- `git`, and the project's toolchain (this repo: a Rust toolchain — `cargo`).
  The tutorial only builds `crates/util`, which has no blockchain dependencies.
- Claude Code (this is what runs the `/skills`).

**Get your own copy**

Click **“Use this template”** on GitHub (or
`gh repo create <your-repo> --template pgebheim/be-agentic --private --clone`)
to get your own copy, then `cd` into it.

**Then just run Claude and let it guide you**

```bash
claude        # then type:
/tutorial     # Claude becomes your guide
```

`/tutorial` is the **interactive walkthrough**: it figures out where you are
from your actual board/branch state, teaches one segment at a time, has *you*
run the real commands, and verifies each checkpoint before moving on — setup →
plan a ticket → turn it into an epic → run it autonomously → close it. It will
run the one-time board bootstrap for you (creates a GitHub Project v2 with the
five Status columns Backlog → Todo → In Progress → In Review → Done, the
labels, and `.claude/config.sh` pointing every skill at *your* board).

Prefer to do it by hand, or read at your own pace?

- **Bootstrap manually:** `.claude/setup.sh` (`--check` to verify prereqs only,
  `--dry-run` to preview). It prints two one-time Project-UI clicks the GitHub
  API can’t set: enable **Auto-add to project** (required — new issues won’t hit
  the board without it) and, optionally, **Item closed → Done**.
- **Read instead of run:** the whole walkthrough is written out in
  **[TUTORIAL.md](TUTORIAL.md)**.

> Porting to a *different* stack? Edit **`AGENTS.md`** (build/test/lint/format +
> conventions) — the skills themselves are language-agnostic. See
> `.claude/WORKFLOW.md`.
