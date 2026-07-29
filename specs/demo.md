# Demo slice — explorer polish + a CLI touch

Three small, independent improvements — the live warm-up for the be-agentic
multi-agent workflow. Each is one unit of work, landable in a single PR, and
carries a concrete acceptance criterion so an agent can run it unattended.

> The real goal is the BFT chain in [`prd.md`](./prd.md) (F2–F6). These three
> are the quick wins we demo; iterating from here to a running chain is the
> exercise left to the audience.

## D1 — Copy a block's digest to the clipboard  · web · explorer

On the block **detail** view, add a copy affordance next to the digest.

Acceptance:
- Clicking it copies the full hex digest to the clipboard.
- A brief "Copied" state confirms, then reverts.
- No backend needed — the explorer runs on the mocked indexer client.

## D2 — Relative timestamps on block rows  · web · explorer

Block **list** rows read "12s ago" instead of a raw epoch, and update as time
passes.

Acceptance:
- A recent timestamp renders a human-relative string ("just now", "12s ago",
  "3m ago", "2h ago").
- The absolute time is still available on hover (the element's `title`).
- A small pure helper (`relativeTime(from, now)`) is unit-tested.

## D3 — `validator --version`  · rust · validator

The `validator` binary gains a `--version` flag.

Acceptance:
- `validator --version` prints the build version and the genesis block hash,
  then exits 0.
- The version-string builder is a pure function with a unit test (no node
  boot required to test it).
